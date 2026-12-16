import AppKit
import ScreenSaver
import Foundation

@main struct SaverLifecycleTests {
    static func expect(_ value:Bool,_ name:String){if !value {fatalError(name)}}
    static func run(_ seconds:Double){RunLoop.main.run(until:Date().addingTimeInterval(seconds))}
    static func main() throws {
        _=NSApplication.shared
        let resources=Bundle.main.resourceURL!,runtime=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try privateDirectory(runtime,create:true)
        try runtime.path.write(to:resources.appendingPathComponent("bridge-path.txt"),atomically:true,encoding:.utf8)
        var config=Settings();config.terminal.provider="command";config.terminal.executable="/usr/bin/printf";config.terminal.arguments=["test"];config.lock.showBtop=true;config.lock.allowCustomTerminal=true
        let store=ConfigurationStore(paths:RuntimePaths(directory:runtime));try store.save(config);try store.apply(config)
        let saver=TerminalWallLockSaver(frame:NSRect(x:0,y:0,width:900,height:600),isPreview:true)!
        let window=NSWindow(contentRect:saver.frame,styleMask:.borderless,backing:.buffered,defer:false);window.contentView=saver
        let monitor=saver.subviews.compactMap{$0 as? MonitorView}.first!
        func snapshot(_ text:String,_ date:Date=Date()){writeSnapshot(BtopSnapshot(date:date,raw:text,source:config.terminal),to:runtime.appendingPathComponent("btop.json"))}
        snapshot("first");saver.startAnimation();run(0.7)
        expect(monitor.frameData?.lines.first?.first?.text=="first","initial frame")
        snapshot("second");run(0.8)
        expect(monitor.frameData?.lines.first?.first?.text=="second","independent timer updates without animateOneFrame callbacks")
        saver.stopAnimation();snapshot("stopped");run(0.8)
        expect(monitor.frameData?.lines.first?.first?.text=="second","stop invalidates timer")
        saver.startAnimation();run(0.7);expect(monitor.frameData?.lines.first?.first?.text=="stopped","repeated start recovers")
        snapshot("stale",Date(timeIntervalSinceNow:-100));run(0.8);expect(!monitor.fresh,"stale snapshots labeled")
        snapshot("recovered");run(0.8);expect(monitor.fresh,"freshness recovers")
        config.lock.showBtop=false;try store.apply(config);run(1.2);expect(monitor.frameData==nil,"running saver hot reload hides disabled terminal")
        let layout=try Settings.read(URL(fileURLWithPath:CommandLine.arguments[2]))
        try store.apply(layout);run(1.2)
        let widgets=saver.subviews.compactMap{$0 as? WidgetWallpaperView}.first!
        expect(monitor.isHidden && !widgets.isHidden && widgets.lockSurface,"Classic to new Lock widget layout")
        expect(widgets.configuration.widgets?.filter{$0.lock}.count==2,"only two public date fields visible")
        try store.apply(config);run(1.3)
        expect(!monitor.isHidden && widgets.isHidden,"live return to Classic")
        let request=runtime.appendingPathComponent("request");expect(FileManager.default.fileExists(atPath:request.path),"collector heartbeat")
        for _ in 0..<5 {saver.stopAnimation();saver.startAnimation();run(0.1)}
        saver.stopAnimation()
        print("PASS: native saver initial frame, timer-only refresh, stop/start, stale recovery, config hot reload, heartbeat and repeated lifecycle")
    }
}
