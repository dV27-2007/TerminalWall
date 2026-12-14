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
    private lazy var shared:URL? = {
        guard let resource=Bundle(for:TerminalWallLockSaver.self).url(forResource:"bridge-path",withExtension:"txt"),let p=try? String(contentsOf:resource,encoding:.utf8) else{return nil}
        let url=URL(fileURLWithPath:p.trimmingCharacters(in:.whitespacesAndNewlines),isDirectory:true)
        guard (try? privateDirectory(url)) != nil else {return nil};return url
    }()
    override init?(frame:NSRect,isPreview:Bool){super.init(frame:frame,isPreview:isPreview);setup()}
    required init?(coder:NSCoder){super.init(coder:coder);setup()}
    private func setup(){animationTimeInterval=1;for view in [monitor,widgets] {view.frame=bounds;view.autoresizingMask=[.width,.height];addSubview(view)};widgets.lockSurface=true;updateVisibility()}
    private func updateVisibility(){monitor.isHidden=settings.widgets != nil;widgets.isHidden=settings.widgets == nil;widgets.configuration=settings}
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
        if let shared=shared {
            if let value=watcher.poll(RuntimePaths(directory:shared).effective) {settings=value;monitor.frameData=nil;updateVisibility()}
            // Heartbeat is a lease, not a per-frame snapshot write. Preview and full-screen instances can coexist.
            if Date().timeIntervalSince(lastRequest)>=2 {try? atomicPrivateWrite(Data("active".utf8),to:shared.appendingPathComponent("request"),durable:false);lastRequest=Date()}
            if settings.widgets != nil {widgets.snapshot=readSnapshot(WidgetSnapshot.self,at:shared.appendingPathComponent("widgets.json"));let second=Int(Date().timeIntervalSince1970);if second != lastDrawSecond {lastDrawSecond=second;widgets.needsDisplay=true};return}
            monitor.fallback=metrics.sample()
            if settings.lockTerminalVisible,let snap=readSnapshot(BtopSnapshot.self,at:shared.appendingPathComponent("btop.json")),snap.source==settings.terminal,let lines=validatedLines(snap.raw) {
                if monitor.frameData?.date != snap.date {monitor.frameData=Frame(lines:lines,date:snap.date)};monitor.fresh=SnapshotFreshness.isFresh(snap.date,interval:settings.terminal.refreshSeconds)
            } else {monitor.frameData=nil;monitor.fresh=false;monitor.fallback += " / collector unavailable"}
            if settings.lock.showDocker,let snap=readSnapshot(DockerSnapshot.self,at:shared.appendingPathComponent("docker.json")) {
                monitor.boxes=snap.boxes;monitor.dockerUpdated=snap.date;monitor.dockerState=SnapshotFreshness.isFresh(snap.date,interval:settings.lock.dockerSeconds) ? snap.state:"STALE / "+snap.state
            } else {monitor.boxes=[];monitor.dockerUpdated=nil}
        } else {monitor.frameData=nil;monitor.fresh=false;monitor.fallback="Private bridge unavailable; open TerminalWall diagnostics"}
        let second=Int(Date().timeIntervalSince1970);if second != lastDrawSecond {lastDrawSecond=second;monitor.needsDisplay=true}
    }
    override var hasConfigureSheet:Bool{false}
    override var configureSheet:NSWindow?{nil}
}
