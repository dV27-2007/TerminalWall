import AppKit
import CoreGraphics
import Darwin

let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/TerminalWall/v1")
let configURL = Settings.defaultURL(uid:getuid())
var settings = (try? Settings.read(RuntimePaths.current.effective)) ?? Settings()
let socket = configURL.deletingLastPathComponent().appendingPathComponent("desktop.sock").path
let cacheURL = root.appendingPathComponent("frame.ansi")
var background:RGB { RGB.hex(settings.theme.background)! }
let prompt: String = {
    let host = command("/usr/sbin/scutil", ["--get", "LocalHostName"], timeout: 1)?.trimmingCharacters(in: .whitespacesAndNewlines)
    return "\(NSUserName())@\(host ?? ProcessInfo.processInfo.hostName.components(separatedBy: ".").first ?? "Mac") ~"
}()
func executable(_ name:String)->String? { ["/opt/homebrew/bin/","/usr/local/bin/","/usr/bin/"].map{$0+name}.first{FileManager.default.isExecutableFile(atPath:$0)} }

struct Frame {
    let lines: [[Span]]
    let date: Date
}
func validatedFrame(_ raw: String, date: Date = Date()) -> Frame? {
    guard raw.utf8.count < 512_000 else { return nil }
    let lines = parseANSI(raw)
    let text = lines.map { $0.map { $0.text }.joined() }.joined(separator: "\n")
    if settings.terminal.isCustom {
        guard validatedLines(raw) != nil else { return nil }
    } else {
        guard lines.count >= rows-1, text.contains("cpu"), text.contains("mem"), text.contains("proc"), text.contains("Total:"), text.contains("Pid:") else { return nil }
    }
    return Frame(lines: Array(lines.prefix(rows)), date: date)
}
func cachedFrame() -> Frame? {
    guard !settings.terminal.isCustom, let attrs = try? FileManager.default.attributesOfItem(atPath: cacheURL.path),
          let date = attrs[.modificationDate] as? Date,
          let size = attrs[.size] as? NSNumber, size.intValue < 512_000,
          let raw = try? String(contentsOf: cacheURL, encoding: .utf8) else { return nil }
    return validatedFrame(raw, date: date)
}
func writeCache(_ raw: String) {
    // This contains local process names and must remain private to this account.
    let tmp = root.appendingPathComponent(".frame-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: tmp) }
    guard FileManager.default.createFile(atPath: tmp.path, contents: Data(raw.utf8), attributes: [.posixPermissions: 0o600]) else { return }
    _ = chmod(tmp.path, 0o600)
    _ = rename(tmp.path, cacheURL.path)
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
final class DesktopView: NSView {
    var frameData: Frame?, boxes: [Box] = [], dockerState = "connecting", fresh = false
    var dockerUpdated: Date? = nil
    var customPanel: [[Span]] = []
    override var isFlipped: Bool { true }
    private let clockFormat: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier:settings.desktop.locale); f.dateFormat = settings.desktop.timeFormat; return f }()
    private let dayFormat: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier:settings.desktop.locale); f.dateFormat = settings.desktop.dayFormat; return f }()
    private let dateFormat: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier:settings.desktop.locale); f.dateFormat = settings.desktop.dateFormat; return f }()
    override func draw(_ dirtyRect: NSRect) {
        ansiPaletteOverride=settings.theme.ansiPalette?.compactMap(RGB.hex)
        defer{ansiPaletteOverride=nil}
        let bg = nsColor(background); bg.setFill(); NSBezierPath(rect:bounds).fill()
        let W = bounds.width, H = bounds.height
        guard W > 0, H > 0 else { return }
        // Three zones: 2.5–40.5% monitor, 41.5–58.5% clock, 60–100% empty.
        let x = W * CGFloat(settings.desktop.x), leftWidth = W * CGFloat(settings.desktop.width)
        let top = max(40, H * CGFloat(settings.desktop.top)), bottom = max(68,H * CGFloat(settings.desktop.bottom))
        let dockerRows = settings.desktop.dockerRows, terminalRows = settings.desktop.showBtop ? rows : 0
        let totalRows = terminalRows + (settings.desktop.showDocker ? dockerRows + 2 : 0) + 4
        let baseFont = NSFont(name:settings.theme.font,size:12) ?? NSFont.monospacedSystemFont(ofSize:12,weight:.regular)
        let unit = ("M" as NSString).size(withAttributes:[.font:baseFont]).width / 12
        let fontSize = max(1,min(CGFloat(settings.desktop.maxFont), leftWidth / (CGFloat(cols)*unit), max(1,H-top-bottom) / (CGFloat(totalRows)*1.35)))
        let font = NSFont(name:settings.theme.font,size:fontSize) ?? NSFont.monospacedSystemFont(ofSize:fontSize,weight:.regular)
        let bold = NSFont(name:settings.theme.boldFont,size:fontSize) ?? font
        let cell = ("M" as NSString).size(withAttributes:[.font:font]).width
        let step = max(ceil(font.ascender-font.descender+font.leading),fontSize*1.26)
        let green = RGB.hex(settings.theme.accent)!, subdued = RGB.hex(settings.theme.muted)!, white = RGB.hex(settings.theme.foreground)!
        if settings.desktop.showBtop || settings.desktop.showDocker {
        // Strict clip: no monitor cell can enter the clock or desktop icon zones.
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect:NSRect(x:x,y:top,width:leftWidth,height:max(0,H-top-bottom))).addClip()
        func drawLine(_ spans:[[Span]].Element, _ row:Int) {
            var column = 0
            for span in spans {
                guard column < cols else { break }
                let text = String(span.text.prefix(cols-column))
                let length = text.count
                guard length > 0 else { continue }
                let s=span.style
                let fg=nsColor(s.reverse ? s.bg:s.fg)
                let rawBG = s.reverse ? s.fg:s.bg
                let spanBG = rawBG == RGB(0,0,0) ? bg : nsColor(rawBG)
                let rect=NSRect(x:x+CGFloat(column)*cell,y:top+CGFloat(row)*step,width:CGFloat(length)*cell,height:step)
                if rawBG != RGB(0,0,0) { spanBG.setFill(); NSBezierPath(rect:rect).fill() }
                NSGraphicsContext.saveGraphicsState(); NSBezierPath(rect:rect).addClip()
                (text as NSString).draw(at:rect.origin,withAttributes:[.font:s.bold ? bold:font,.foregroundColor:s.dim ? fg.blended(withFraction:0.32,of:bg) ?? fg:fg])
                NSGraphicsContext.restoreGraphicsState(); column += length
            }
        }
        func plain(_ text:String, _ color:RGB, _ row:Int) { var s=Style(); s.fg=color; drawLine([Span(text:text,style:s)],row) }
        plain(settings.desktop.showHost ? prompt : settings.desktop.title,green,0)
        if settings.desktop.showBtop {
        if let data = frameData {
            for (i,line) in data.lines.enumerated() { drawLine(line,i+2) }
        } else {
            // First launch has no invented samples: show a ready layout immediately.
            plain(border(settings.terminal.isCustom ? settings.terminal.displayName : "cpu / mem / proc"),green,2)
            for i in 0..<rows-2 {
                let content = i == 2 ? "Starting \(settings.terminal.displayName)..." : i == 4 ? "Waiting for first real sample" : ""
                plain("│"+fit(content,cols-2)+"│",subdued,i+3)
            }
            plain("└"+String(repeating:"─",count:cols-2)+"┘",green,rows+1)
        }
        }
        let footer = terminalRows+2
        var page = 0, pages = 1
        if settings.desktop.showDocker && settings.desktopCustomPanel {
            plain(border(settings.desktop.panelTitle ?? "Custom panel"),green,footer)
            for r in 0..<dockerRows {
                let content = r < customPanel.count ? customPanel[r] : []
                let text = String(content.map{$0.text}.joined().prefix(cols-2))
                if r == 0 && customPanel.isEmpty { plain("│"+fit(dockerState,cols-2)+"│",subdued,footer+1+r) }
                else { plain("│"+text+String(repeating:" ",count:max(0,cols-2-text.count))+"│",white,footer+1+r) }
            }
            plain("└"+String(repeating:"─",count:cols-2)+"┘",green,footer+dockerRows+1)
        } else if settings.desktop.showDocker {
        let state = dockerUpdated == nil ? "connecting" : dockerState
        plain(border("docker / \(state)"),green,footer)
        let perPage=dockerRows*2; pages=max(1,(boxes.count+perPage-1)/perPage)
        page=Int(Date().timeIntervalSince1970/settings.desktop.pageSeconds)%pages
        let items=Array(boxes.dropFirst(page*perPage).prefix(perPage))
        let leftSlot=(cols-3)/2, rightSlot=cols-3-leftSlot
        for r in 0..<dockerRows {
            func slot(_ i:Int, _ width:Int)->String {
                guard i<items.count else {
                    return fit(i==0 && boxes.isEmpty ? (dockerUpdated == nil ? " waiting for Docker..." : " no active containers reported") : "",width)
                }
                let b=items[i]
                return " " + fit(b.name,width-18) + " " + fit(b.context,12) + " UP "
            }
            plain("│"+slot(r,leftSlot)+"│"+slot(r+dockerRows,rightSlot)+"│",green,footer+1+r)
        }
        plain("└"+String(repeating:"─",count:cols-2)+"┘",green,footer+dockerRows+1)
        }
        let status: String
        if !settings.desktop.showBtop { status="TERMINAL OFF" } else if let data=frameData {
            status=fresh && Date().timeIntervalSince(data.date)<max(4,settings.terminal.refreshSeconds*3) ? "LIVE" : "CACHED · \(clockFormat.string(from:data.date)) · waiting for live"
        } else { status="STARTING" }
        plain("\(status)   ·   \(page+1)/\(pages)   ·   \(settings.terminal.displayName) \(settings.terminal.refreshSeconds)s / \(settings.desktopCustomPanel ? "panel" : "docker") \(settings.desktop.dockerSeconds)s",fresh ? subdued:white,footer+(settings.desktop.showDocker ? dockerRows+2 : 0))
        NSGraphicsContext.restoreGraphicsState()
        }
        // Live clock only on the desktop; never written into the system wallpaper.
        guard settings.desktop.showClock else { return }
        let clockTop = max(40,H*CGFloat(settings.desktop.clockTop))
        let zone=NSRect(x:W*CGFloat(settings.desktop.clockCenter-settings.desktop.clockWidth/2),y:clockTop,width:W*CGFloat(settings.desktop.clockWidth),height:min(H-clockTop,H*0.24))
        NSGraphicsContext.saveGraphicsState(); NSBezierPath(rect:zone).addClip()
        func center(_ text:String, size:CGFloat, color:RGB, y:CGFloat, weight:NSFont.Weight = .regular) {
            let measure=NSFont.monospacedSystemFont(ofSize:size,weight:weight)
            let actual=(text as NSString).size(withAttributes:[.font:measure]).width
            let f=NSFont.monospacedSystemFont(ofSize:size*min(1,max(1,zone.width-6)/max(1,actual)),weight:weight)
            let attr:[NSAttributedString.Key:Any]=[.font:f,.foregroundColor:nsColor(color)]
            let width=(text as NSString).size(withAttributes:attr).width
            (text as NSString).draw(at:NSPoint(x:zone.midX-width/2,y:y),withAttributes:attr)
        }
        clockFormat.dateFormat=settings.desktop.timeFormat;dayFormat.dateFormat=settings.desktop.dayFormat;dateFormat.dateFormat=settings.desktop.dateFormat
        clockFormat.locale=Locale(identifier:settings.desktop.locale);dayFormat.locale=clockFormat.locale;dateFormat.locale=clockFormat.locale
        let now=Date(), timeSize=min(CGFloat(settings.desktop.clockSize),zone.width/3.4), small=min(15,zone.width/10)
        center(clockFormat.string(from:now),size:timeSize,color:white,y:clockTop+4,weight:.medium)
        center(dayFormat.string(from:now),size:small,color:green,y:clockTop+timeSize*1.30)
        center(dateFormat.string(from:now),size:small,color:subdued,y:clockTop+timeSize*1.30+small*1.7)
        NSGraphicsContext.restoreGraphicsState()
    }
}
final class DesktopWindow:NSWindow {override var canBecomeKey:Bool{false};override var canBecomeMain:Bool{false}}
final class Delegate:NSObject,NSApplicationDelegate {
    var windows:[DesktopWindow]=[],status:NSStatusItem?,timer:Timer?,paused=false,locked=false,sleeping=false,active=true
    var suspended:Bool {paused || locked || sleeping || !active}
    let watcher=ConfigurationWatcher()
    var lastRequest=Date.distantPast,lastTick=Date.distantPast,frameData:Frame?,widgetSnapshot:WidgetSnapshot?,dockerSnapshot:DockerSnapshot?,panelSample:WidgetSample?
    var manager:NSWindow?,model:ManagementModel!,child:Process?
    var terminationSignals:[DispatchSourceSignal]=[]
    func applicationDidFinishLaunching(_ notification:Notification){
        do {try bootstrapRuntime()} catch {let a=NSAlert();a.messageText="TerminalWall could not start";a.informativeText=String(describing:error);a.runModal();NSApp.terminate(nil);return}
        for sig in [SIGTERM,SIGINT] {signal(sig,SIG_IGN);let source=DispatchSource.makeSignalSource(signal:sig,queue:.main);source.setEventHandler{NSApp.terminate(nil)};source.resume();terminationSignals.append(source)}
        model=ManagementModel(delegate:self)
        if !FileManager.default.fileExists(atPath:RuntimePaths.current.directory.appendingPathComponent("welcome-seen").path) {model.section="Welcome";try? atomicPrivateWrite(Data("1".utf8),to:RuntimePaths.current.directory.appendingPathComponent("welcome-seen"))}
        installMainMenu()
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength);status?.button?.title=">_"
        let menu=NSMenu();for (title,action) in [("Open TerminalWall…",#selector(manage)),("Pause / Resume Wallpaper",#selector(toggle)),("Open Configuration Folder",#selector(openSettings)),("Quit TerminalWall",#selector(quit))]{let item=NSMenuItem(title:title,action:action,keyEquivalent:action == #selector(quit) ? "q":"");item.target=self;menu.addItem(item)};status?.menu=menu
        NotificationCenter.default.addObserver(self,selector:#selector(rebuild),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        let nc=NSWorkspace.shared.notificationCenter
        nc.addObserver(self,selector:#selector(inactive),name:NSWorkspace.sessionDidResignActiveNotification,object:nil)
        nc.addObserver(self,selector:#selector(activated),name:NSWorkspace.sessionDidBecomeActiveNotification,object:nil)
        nc.addObserver(self,selector:#selector(sleep),name:NSWorkspace.screensDidSleepNotification,object:nil)
        nc.addObserver(self,selector:#selector(wake),name:NSWorkspace.screensDidWakeNotification,object:nil)
        let dc=DistributedNotificationCenter.default()
        dc.addObserver(self,selector:#selector(lockEvent(_:)),name:Notification.Name("com.apple.screenIsLocked"),object:nil)
        dc.addObserver(self,selector:#selector(unlockEvent(_:)),name:Notification.Name("com.apple.screenIsUnlocked"),object:nil)
        rebuild();ensureCollector()
        let t=Timer(timeInterval:1,repeats:true){[weak self] _ in self?.tick()};t.tolerance=0.1;RunLoop.main.add(t,forMode:.common);timer=t;tick()
        if !CommandLine.arguments.contains("--background") {manage()}
    }
    @objc func showAbout(){NSApp.orderFrontStandardAboutPanel(options:[.applicationName:"TerminalWall",.applicationVersion:ProductInfo.version,.version:Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "104"])}
    func installMainMenu(){
        let main=NSMenu(),appMenu=NSMenu(),appItem=NSMenuItem();appItem.submenu=appMenu;main.addItem(appItem)
        let about=appMenu.addItem(withTitle:"About TerminalWall",action:#selector(showAbout),keyEquivalent:"");about.target=self
        let settingsItem=appMenu.addItem(withTitle:"Settings…",action:#selector(manage),keyEquivalent:",");settingsItem.target=self
        appMenu.addItem(.separator());appMenu.addItem(withTitle:"Quit TerminalWall",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit=NSMenu(title:"Edit"),editItem=NSMenuItem(title:"Edit",action:nil,keyEquivalent:"");editItem.submenu=edit;main.addItem(editItem)
        for (title,selector,key) in [("Cut",#selector(NSText.cut(_:)),"x"),("Copy",#selector(NSText.copy(_:)),"c"),("Paste",#selector(NSText.paste(_:)),"v"),("Select All",#selector(NSText.selectAll(_:)),"a")] {edit.addItem(withTitle:title,action:selector,keyEquivalent:key)}
        let window=NSMenu(title:"Window"),windowItem=NSMenuItem(title:"Window",action:nil,keyEquivalent:"");windowItem.submenu=window;main.addItem(windowItem);window.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w");window.addItem(withTitle:"Minimize",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m");NSApp.mainMenu=main;NSApp.windowsMenu=window
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {manage();return true}
    func bootstrapRuntime() throws {
        try privateDirectory(RuntimePaths.current.directory,create:true)
        let store=ConfigurationStore(paths:RuntimePaths.current)
        if !FileManager.default.fileExists(atPath:configURL.path) {try store.save(Settings.starter())}
        if !FileManager.default.fileExists(atPath:RuntimePaths.current.applied.path) {try store.apply(Settings.read(configURL))}
        settings=try Settings.read(RuntimePaths.current.effective)
    }
    func ensureCollector(){
        let healthURL=RuntimePaths.current.directory.appendingPathComponent("health.json")
        if let health=readSnapshot(Health.self,at:healthURL),SnapshotFreshness.isFresh(health.date,interval:3) {return}
        if child?.isRunning == true {return}
        guard let resources=Bundle.main.resourceURL else{return}
        let exe=resources.appendingPathComponent("Runtime/collector")
        guard FileManager.default.isExecutableFile(atPath:exe.path) else{return}
        let process=Process();process.executableURL=exe;process.arguments=[RuntimePaths.current.directory.path,resources.appendingPathComponent("Runtime").path]
        process.standardOutput=FileHandle.nullDevice;process.standardError=FileHandle.nullDevice
        do {try process.run();child=process} catch {model?.message="Collector failed: \(error)"}
    }
    @objc func rebuild(){
        windows.forEach{$0.orderOut(nil)};windows=[]
        for screen in NSScreen.screens {
            let win=DesktopWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
            win.setFrame(screen.frame,display:false);win.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopWindow))+1)
            win.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle];win.ignoresMouseEvents=true;win.hasShadow=false;win.isOpaque=true;win.isReleasedWhenClosed=false;win.backgroundColor=nsColor(background)
            win.contentView=settings.widgets == nil ? DesktopView(frame:NSRect(origin:.zero,size:screen.frame.size)):WidgetWallpaperView(frame:NSRect(origin:.zero,size:screen.frame.size));windows.append(win)
            if !suspended{win.orderBack(nil)}
        }
        refreshViews()
    }
    func populate(_ view:NSView,configuration:Settings?=nil){
        if let v=view as? WidgetWallpaperView {v.configuration=configuration ?? settings;v.snapshot=widgetSnapshot;v.needsDisplay=true}
        if let v=view as? DesktopView {v.frameData=frameData;v.fresh=frameData.map{SnapshotFreshness.isFresh($0.date,interval:settings.terminal.refreshSeconds)} ?? false;v.boxes=dockerSnapshot?.boxes ?? [];v.dockerState=dockerSnapshot?.state ?? "Waiting for collector";v.dockerUpdated=dockerSnapshot?.date;v.customPanel=panelSample.map{parseANSI($0.text.isEmpty ? $0.state:$0.text)} ?? [];v.needsDisplay=true}
    }
    func refreshViews(){for win in windows {if let v=win.contentView {populate(v)}}}
    func sync(){if suspended {windows.forEach{$0.orderOut(nil)}} else {windows.forEach{$0.orderBack(nil)};tick()}}
    @objc func toggle(){paused.toggle();model?.objectWillChange.send();sync()}
    @objc func inactive(){active=false;sync()}
    @objc func activated(){active=true;sync()}
    @objc func sleep(){sleeping=true;sync()}
    @objc func wake(){sleeping=false;sync()}
    @objc func lockEvent(_ n:Notification){locked=true;sync()}
    @objc func unlockEvent(_ n:Notification){locked=false;sync()}
    @objc func manage(){
        if manager == nil {manager=makeManagementWindow(model:model)}
        NSApp.setActivationPolicy(.regular);manager?.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    @objc func openSettings(){NSWorkspace.shared.open(RuntimePaths.current.directory)}
    @objc func quit(){NSApp.terminate(nil)}
    func applicationWillTerminate(_ notification:Notification){timer?.invalidate();child?.terminate()}
    func tick(){
        let now=Date()
        if let value=watcher.poll(RuntimePaths.current.effective) {let changed=(settings.widgets==nil) != (value.widgets==nil);settings=value;frameData=nil;if changed {rebuild()}}
        if !suspended || manager?.isVisible == true {
            if now.timeIntervalSince(lastRequest)>=2 {try? atomicPrivateWrite(Data("active".utf8),to:RuntimePaths.current.directory.appendingPathComponent("desktop-request"),durable:false);lastRequest=now}
            let directory=RuntimePaths.current.directory
            if let snap=readSnapshot(BtopSnapshot.self,at:directory.appendingPathComponent("btop.json")),snap.source==settings.terminal {if frameData?.date != snap.date {frameData=Frame(lines:Array(parseANSI(snap.raw).prefix(rows)),date:snap.date)}}
            else {frameData=nil}
            dockerSnapshot=readSnapshot(DockerSnapshot.self,at:directory.appendingPathComponent("docker.json"))
            panelSample=readSnapshot(WidgetSample.self,at:directory.appendingPathComponent("panel.json"))
            widgetSnapshot=readSnapshot(WidgetSnapshot.self,at:directory.appendingPathComponent("widgets.json"))
            refreshViews();model?.pulse+=1
        }
        if now.timeIntervalSince(lastTick)>=10 {lastTick=now;ensureCollector()}
    }
}
struct Health:Codable {var date:Date;var configurationError:String?;var jobs:Int;var active:Bool}
umask(0o077)
let app=NSApplication.shared
var instance:InstanceLease?
do {try privateDirectory(RuntimePaths.current.directory,create:true);instance=try InstanceLease(RuntimePaths.current.directory.appendingPathComponent("desktop.lease"))} catch {fputs("TerminalWall: \(error)\n",stderr);exit(1)}
let delegate=Delegate();app.delegate=delegate;app.setActivationPolicy(.accessory);app.run()
