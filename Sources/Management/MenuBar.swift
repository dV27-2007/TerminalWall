import AppKit

extension Delegate: NSWindowDelegate {
    var disabledMarker:URL { RuntimePaths.current.directory.appendingPathComponent("desktop-disabled") }
    private var welcomeMarker:URL { RuntimePaths.current.directory.appendingPathComponent("welcome-seen") }

    func installStatusItem() {
        let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status=item
        let glyph=NSImage(systemSymbolName:"terminal",accessibilityDescription:"TerminalWall")
        glyph?.isTemplate=true
        item.button?.image=glyph
        if glyph == nil { item.button?.title=">_" }
        item.button?.setAccessibilityLabel("TerminalWall")
        item.button?.toolTip="TerminalWall"
        let menu=NSMenu(title:"TerminalWall")
        func entry(_ title:String,_ action:Selector,_ icon:String,_ shortcut:String="") {
            let row=menu.addItem(withTitle:title,action:action,keyEquivalent:shortcut)
            row.target=self
            row.image=NSImage(systemSymbolName:icon,accessibilityDescription:nil)
        }
        entry("Open Editor",#selector(manage),"rectangle.and.pencil.and.ellipsis")
        entry("Presets",#selector(showPresets),"square.grid.2x2")
        menu.addItem(.separator())
        entry(wallpaperAction,#selector(toggle),"desktopcomputer")
        entry("Reload Configuration",#selector(reloadConfiguration),"arrow.clockwise")
        menu.addItem(.separator())
        entry("Settings…",#selector(showSettings),"gearshape",",")
        entry("Diagnostics",#selector(showDiagnostics),"waveform.path.ecg")
        entry("GitHub",#selector(openProject),"arrow.up.right.square")
        entry("About TerminalWall",#selector(showAbout),"info.circle")
        menu.addItem(.separator())
        entry("Quit TerminalWall",#selector(quit),"power","q")
        item.menu=menu
    }
    var wallpaperAction:String { (paused ? "Enable":"Disable")+" Desktop Wallpaper" }
    @objc func toggle() {
        do {
            if paused { try FileManager.default.removeItem(at:disabledMarker) }
            else { try atomicPrivateWrite(Data("1".utf8),to:disabledMarker) }
            paused.toggle()
            status?.menu?.items.first{$0.action == #selector(toggle)}?.title=wallpaperAction
            model.objectWillChange.send()
            sync()
        } catch {showDiagnostics();model.message="Wallpaper switch failed. \(error)"}
    }
    @objc func reloadConfiguration() {
        // A reload must never promote a saved draft or discard inspector edits.
        do {
            let live=try Settings.read(RuntimePaths.current.effective)
            let rebuildNeeded=(live.widgets == nil) != (settings.widgets == nil)
            settings=live;configurationChanged=true
            frameData=nil
            if rebuildNeeded {rebuild()}
            tick()
            model.message="Reloaded the applied configuration. Editor draft preserved."
        } catch {showDiagnostics();model.message="Kept the last valid wallpaper. \(error)"}
    }
    func openDefaultWindow() {
        show(FileManager.default.fileExists(atPath:welcomeMarker.path) ? "Editor":"Welcome")
    }
    @objc func manage() { show("Editor") }
    @objc func showPresets() { show("Presets") }
    @objc func showSettings() { show("General") }
    @objc func showDiagnostics() { show("Diagnostics") }
    @objc func openProject() {NSWorkspace.shared.open(URL(string:"https://github.com/dV27-2007/TerminalWall")!)}
    func show(_ section:String) {
        if !FileManager.default.fileExists(atPath:welcomeMarker.path) {
            try? atomicPrivateWrite(Data("1".utf8),to:welcomeMarker)
        }
        model.section=section
        if manager == nil {
            manager=makeManagementWindow(model:model)
            manager?.delegate=self
            manager?.isRestorable=false
            manager?.setAccessibilityLabel("TerminalWall editor")
        }
        if manager?.isMiniaturized == true {manager?.deminiaturize(nil)}
        // Only explicit opens request focus. Cooperative activation alone can leave
        // an agent window visible but unable to receive keyboard input.
        NSApp.activate(ignoringOtherApps:true)
        manager?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification) {
        if let window=notification.object as? NSWindow, window === manager {
            // Keep the draft and argument buffers, release the SwiftUI view tree and thumbnails.
            model.builder?.cancel();model.builder=nil
            window.delegate=nil
            manager=nil
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {false}
}
