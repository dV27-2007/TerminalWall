import AppKit
import ScreenSaver
import Darwin
func loadSaverSettings() -> Settings {
    func privateFallback() -> Settings { var s=Settings(); s.lock.showBtop=false; s.lock.showDocker=false; return s }
    guard let resource=Bundle(for:TerminalWallLockSaver.self).url(forResource:"bridge-path",withExtension:"txt"), let path=try? String(contentsOf:resource,encoding:.utf8) else {return privateFallback()}
    return (try? Settings.read(RuntimePaths(directory:URL(fileURLWithPath:path.trimmingCharacters(in:.whitespacesAndNewlines))).effective)) ?? privateFallback()
}
var settings=loadSaverSettings()
var background:RGB { RGB.hex(settings.theme.background)! }
struct Frame {
    let lines: [[Span]]
    let date: Date
}
func nsColor(_ rgb:RGB)->NSColor {NSColor(srgbRed:CGFloat(max(0,min(255,rgb.r)))/255,green:CGFloat(max(0,min(255,rgb.g)))/255,blue:CGFloat(max(0,min(255,rgb.b)))/255,alpha:1)}
func fit(_ s: String, _ n: Int) -> String {
    let clean = String(s.unicodeScalars.filter { $0.value >= 32 && $0.value < 127 }.map(Character.init))
    let clipped = clean.count > n ? String(clean.prefix(max(0,n-1))) + "~" : clean
    return clipped + String(repeating: " ", count: max(0,n-clipped.count))
}
func border(_ title: String, width: Int = cols) -> String {
    let t = String(("─ " + title + " ").prefix(width-2))
    return "┌" + t + String(repeating: "─", count: max(0,width-2-t.count)) + "┐"
}
@objc(TerminalWallLockSaver)
final class TerminalWallLockSaver: ScreenSaverView {
    private let monitor=MonitorView(frame:.zero),widgets=WidgetWallpaperView(frame:.zero),metrics=NativeMetrics()
    private var running=false,timer:Timer?,lastPulse=Date.distantPast,lastRequest=Date.distantPast
    private let watcher=ConfigurationWatcher()
    private var lastDrawSecond:Int = -1
    private var raw:String?,lastPage = -1
    private var changed=true
    private lazy var shared:URL? = {
        guard let resource=Bundle(for:TerminalWallLockSaver.self).url(forResource:"bridge-path",withExtension:"txt"),let p=try? String(contentsOf:resource,encoding:.utf8) else{return nil}
        let url=URL(fileURLWithPath:p.trimmingCharacters(in:.whitespacesAndNewlines),isDirectory:true)
        guard (try? privateDirectory(url)) != nil else {return nil};return url
    }()
    override init?(frame:NSRect,isPreview:Bool){super.init(frame:frame,isPreview:isPreview);setup()}
    required init?(coder:NSCoder){super.init(coder:coder);setup()}
    private func setup(){WidgetWallpaperView.classicPainter={paintClassic($0,$1,$2,desktop:nil)};animationTimeInterval=1;for view in [monitor,widgets] {view.frame=bounds;view.autoresizingMask=[.width,.height];addSubview(view)};widgets.lockSurface=true;updateVisibility()}
    private var resetWidgets=true
    private func updateVisibility(){resetWidgets=true;raw=nil;changed=true;monitor.isHidden=settings.widgets != nil;widgets.isHidden=settings.widgets == nil;widgets.configuration=settings}
    override func startAnimation(){
        super.startAnimation();timer?.invalidate();running=true;lastPulse = .distantPast
        settings=loadSaverSettings();updateVisibility()
        // Modern hosts sometimes suppress animateOneFrame while a subview does the drawing.
        // A retained common-mode timer owns polling; the native callback is an additional opportunity.
        let t=Timer(timeInterval:0.5,repeats:true){[weak self] _ in self?.pulse()};t.tolerance=0.05;RunLoop.main.add(t,forMode:.common);timer=t;pulse()
    }
    override func stopAnimation(){running=false;timer?.invalidate();timer=nil;super.stopAnimation()}
    deinit {timer?.invalidate()}
    override func animateOneFrame(){pulse()}
    private func pulse(){
        guard running,Date().timeIntervalSince(lastPulse)>=0.45 else{return};lastPulse=Date()
        let oldFresh=monitor.fresh,oldState=monitor.dockerState,oldBoxes=monitor.boxes,oldFallback=monitor.fallback
        let hadTerminal=monitor.frameData != nil,hadDocker=monitor.dockerUpdated != nil
        if let shared=shared {
            if let value=watcher.poll(RuntimePaths(directory:shared).effective) {settings=value;monitor.frameData=nil;updateVisibility()}
            // Heartbeat is a lease, not a per-frame snapshot write. Preview and full-screen instances can coexist.
            if Date().timeIntervalSince(lastRequest)>=2 {renewRequest(shared.appendingPathComponent("request"));lastRequest=Date()}
            if let items=settings.widgets {
                let second=Int(Date().timeIntervalSince1970)
                if resetWidgets || second != lastDrawSecond {
                    let providers=items.contains{$0.enabled && $0.lock && ![WidgetKind.clock,.date,.text].contains($0.kind)}
                    let snap=providers ? readSnapshot(WidgetSnapshot.self,at:shared.appendingPathComponent("widgets.json")):nil
                    widgets.refresh(settings,snap,reset:resetWidgets);resetWidgets=false;lastDrawSecond=second
                }
                return
            }

            if settings.lockTerminalVisible,let snap=readSnapshot(BtopSnapshot.self,at:shared.appendingPathComponent("btop.json")),snap.source==settings.terminal {
                if raw != snap.raw {
                    raw=snap.raw;changed=true
                    monitor.frameData=validatedLines(snap.raw).map{Frame(lines:$0,date:snap.date)}
                } else if let previous=monitor.frameData {
                    monitor.frameData=Frame(lines:previous.lines,date:snap.date)
                }
                monitor.fresh=SnapshotFreshness.isFresh(snap.date,interval:settings.terminal.refreshSeconds)
            } else {
                raw=nil;monitor.frameData=nil;monitor.fresh=false
                if settings.lockTerminalVisible {monitor.fallback=metrics.sample()+" / collector unavailable"}
            }
            if settings.lock.showDocker,let snap=readSnapshot(DockerSnapshot.self,at:shared.appendingPathComponent("docker.json")) {
                monitor.boxes=snap.boxes;monitor.dockerUpdated=snap.date;monitor.dockerState=SnapshotFreshness.isFresh(snap.date,interval:settings.lock.dockerSeconds) ? snap.state:"STALE / "+snap.state
            } else {monitor.boxes=[];monitor.dockerUpdated=nil}
        } else {monitor.frameData=nil;monitor.fresh=false;monitor.fallback="Private bridge unavailable; open TerminalWall diagnostics"}
        let count=settings.lock.dockerRows*2,pages=max(1,(monitor.boxes.count+count-1)/count)
        let page=Int(Date().timeIntervalSince1970/settings.lock.pageSeconds)%pages
        if oldFresh != monitor.fresh || oldState != monitor.dockerState || oldBoxes != monitor.boxes ||
           oldFallback != monitor.fallback || hadTerminal != (monitor.frameData != nil) || hadDocker != (monitor.dockerUpdated != nil) || page != lastPage {changed=true}
        lastPage=page
        let second=Int(Date().timeIntervalSince1970)
        if changed && second != lastDrawSecond {lastDrawSecond=second;changed=false;monitor.needsDisplay=true}
    }
    override var hasConfigureSheet:Bool{false}
    override var configureSheet:NSWindow?{nil}
}
