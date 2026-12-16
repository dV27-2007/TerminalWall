import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class ManagementModel:ObservableObject {
    weak var delegate:Delegate?
    weak var canvas:EditorSurface?
    @Published var draft:Settings
    @Published var selection:String?
    @Published var builder:WidgetBuilder?
    @Published var section="Editor"
    @Published var lockSurface=false
    @Published var pulse=0
    @Published var message=""
    @Published var argumentText="[]"
    private var argumentOwner:String?
    private var argumentBuffers:[String:String]=[:]
    @Published var terminalInput=""
    @Published var previewDisplay=0
    var previewSize:NSSize {let screens=NSScreen.screens;return screens.indices.contains(previewDisplay) ? screens[previewDisplay].frame.size:NSSize(width:1440,height:900)}
    @Published var operation=false
    init(delegate:Delegate){self.delegate=delegate;draft=(try? Settings.read(configURL)) ?? settings}
    var widgets:[Widget] {draft.editableWidgets()}
    private func materialize(){if draft.widgets==nil {draft.widgets=draft.editableWidgets()}}
    func editWidget(_ item:Widget?=nil){
        perform {
            try commitArguments()
            builder=WidgetBuilder(item:item,lock:lockSurface)
        }
    }
    func accept(_ widget:Widget) {
        materialize()
        if let index=draft.widgets?.firstIndex(where:{$0.id==widget.id}) {
            draft.widgets?[index]=widget
        } else {draft.widgets?.append(widget)}
        clearArgumentBuffers()
        selection=widget.id
        if widget.needsCommand {prepareArguments(widget)}
        builder?.cancel();builder=nil
        message="Draft updated. Apply to use it on your wallpaper."
    }
    var selected:Widget? {widgets.first{$0.id==selection}}
    var dirty:Bool { canonical(draft) != canonicalFile(RuntimePaths.current.effective) }
    var statusText:String {
        if hasPendingArgumentChanges || canonical(draft) != canonicalFile(configURL) {return "Unsaved changes"}
        return dirty ? "Saved · not applied":"Applied"
    }
    private func canonical(_ value:Settings)->Data? {try? encodeConfig(value)}
    private func canonicalFile(_ url:URL)->Data? {(try? Settings.read(url)).flatMap{try? encodeConfig($0)}}
    func refreshPreview() {
        guard builder==nil,let canvas=canvas,canvas.window?.isVisible == true else{return}
        if let items=draft.widgets,!items.contains(where:{$0.enabled && (lockSurface ? $0.lock:$0.desktop) && $0.kind != .text}) {return}
        canvas.needsDisplay=true
    }
    func editorSnapshot(applied:Settings)->WidgetSnapshot? {
        if applied.widgets != nil {return delegate?.widgetSnapshot}
        var samples=[String:WidgetSample]()
        for item in widgets where item.classicRole != nil {
            if item.classicRole == .terminal,let raw=delegate?.lastRaw,let date=delegate?.frameData?.date,
               item.approved && item.executable==applied.editableWidgets().first?.executable && item.arguments==applied.editableWidgets().first?.arguments && item.expandedDirectory==nil {
                samples[item.id]=WidgetSample(date:date,text:raw,state:"Live",providerKey:item.providerKey)
            }
            if item.kind == .command,item.approved,item.executable==applied.desktop.panelExecutable,item.arguments==applied.desktop.panelArguments,item.expandedDirectory==nil,let current=delegate?.panelSample {
                samples[item.id]=WidgetSample(date:current.date,text:current.text,state:current.state,providerKey:item.providerKey)
            }
            if item.kind == .docker,let docker=delegate?.dockerSnapshot {
                samples[item.id]=WidgetSample(date:docker.date,text:"",state:docker.state,providerKey:item.providerKey,containers:docker.boxes)
            }
        }
        return WidgetSnapshot(date:Date(),samples:samples,configuration:"draft")
    }
    func startLayout(){clearArgumentBuffers();draft=Settings.starter();selection=draft.widgets?.first?.id;section="Editor";message="Starter layout loaded. Apply when ready. No extra tools required."}
    func resetPositions(){
        materialize();guard var items=draft.widgets,!items.isEmpty else{return}
        let columns=max(1,Int(ceil(sqrt(Double(items.count)*Double(previewSize.width/max(1,previewSize.height)))))),rows=max(1,Int(ceil(Double(items.count)/Double(columns))))
        let gap=0.02,width=(0.9-Double(columns-1)*gap)/Double(columns),height=((lockSurface ? 0.64:0.88)-Double(rows-1)*gap)/Double(rows)
        for index in items.indices {let f=LayoutRect(x:0.05+Double(index%columns)*(width+gap),y:(lockSurface ? 0.22:0.06)+Double(index/columns)*(height+gap),width:width,height:height).clamped();if lockSurface {items[index].lockFrame=f}else{items[index].frame=f}}
        draft.widgets=items;message="Positions reset on this surface. Content and appearance preserved; Apply when ready."
    }
    func emptyLayout(){clearArgumentBuffers();draft.widgets=[];selection=nil;section="Editor";message="Empty layout. Add your first widget below."}
    private func encodedArguments(_ args:[String])->String {String(decoding:(try? JSONEncoder().encode(args)) ?? Data("[]".utf8),as:UTF8.self)}
    func prepareArguments(_ widget:Widget){
        if let owner=argumentOwner {argumentBuffers[owner]=argumentText}
        argumentOwner=widget.id;argumentText=argumentBuffers[widget.id] ?? encodedArguments(widget.arguments)
    }
    private func pendingArguments()->[String:String] {var values=argumentBuffers;if let owner=argumentOwner {values[owner]=argumentText};return values}
    private var hasPendingArgumentChanges:Bool {
        pendingArguments().contains {id,text in
            guard let widget=widgets.first(where:{$0.id==id}),widget.needsCommand else{return false}
            return text.data(using:.utf8).flatMap{try? JSONDecoder().decode([String].self,from:$0)} != widget.arguments
        }
    }
    func commitArguments() throws {
        var values:[String:[String]]=[:]
        for (id,text) in pendingArguments() {
            guard let widget=widgets.first(where:{$0.id==id}),widget.needsCommand else{continue}
            guard let data=text.data(using:.utf8),let args=try? JSONDecoder().decode([String].self,from:data) else {throw ConfigError("\(widget.name): arguments must be a JSON string array, for example [\"--version\"].")}
            values[id]=args
        }
        for (id,args) in values {if let i=widgets.firstIndex(where:{$0.id==id}),widgets[i].arguments != args {materialize();draft.widgets![i].arguments=args;draft.widgets![i].approved=false}}
        argumentBuffers=[:]
        if let owner=argumentOwner,let widget=widgets.first(where:{$0.id==owner}) {argumentText=encodedArguments(widget.arguments)}
    }
    private func clearArgumentBuffers(){argumentBuffers=[:];argumentOwner=nil;argumentText="[]"}
    var argumentError:String? {
        guard let w=selected,w.needsCommand else{return nil}
        return (argumentText.data(using:.utf8).flatMap{try? JSONDecoder().decode([String].self,from:$0)}) == nil ? "Use a JSON array of strings, such as [\"-l\", \"1\"].":nil
    }
    var dependencyMessage:String? {
        guard let w=selected else{return nil}
        if w.kind == .terminal,findExecutable("tmux")==nil {return "Missing tmux. With Homebrew, run brew install tmux."}
        if w.needsCommand && !FileManager.default.isExecutableFile(atPath:NSString(string:w.executable).expandingTildeInPath) {let name=URL(fileURLWithPath:w.executable).lastPathComponent
            return ["btop","htop","fastfetch"].contains(name) ? "Check the executable path or run brew install "+name:"Executable not found. Choose an installed program or disable this widget."}
        return nil
    }
    func showGuide(){if let url=Bundle.main.url(forResource:"Quick Start",withExtension:"html") {NSWorkspace.shared.open(url)}else{message="Read docs/INSTALLATION.md in the source archive."}}

    func convert(){draft.widgets=draft.editableWidgets();selection=draft.widgets?.first?.id;message="Widget layout created. Classic remains available in Presets."}
    func add(_ kind:WidgetKind){if draft.widgets==nil {convert()};var w=Widget.make(kind);w.desktop = !lockSurface;w.lock=lockSurface;draft.widgets?.append(w);selection=w.id;if w.needsCommand {prepareArguments(w)}}
    func update(_ change:(inout Widget)->Void){materialize();guard let index=draft.widgets?.firstIndex(where:{$0.id==selection}) else{return};var w=draft.widgets![index];let key=w.providerKey,approved=w.approved,oldArgs=w.arguments;change(&w);if oldArgs != w.arguments {argumentBuffers[w.id]=encodedArguments(w.arguments);if argumentOwner==w.id {argumentText=encodedArguments(w.arguments)}};if key != w.providerKey && w.approved==approved {w.approved=false};draft.widgets![index]=w}
    func binding<T>(_ key:WritableKeyPath<Widget,T>)->Binding<T> {Binding(get:{(self.selected ?? Widget())[keyPath:key]},set:{v in self.update{$0[keyPath:key]=v}})}
    func remove(){materialize();if let id=selection {argumentBuffers.removeValue(forKey:id);if argumentOwner==id {argumentOwner=nil;argumentText="[]"}};draft.widgets?.removeAll{$0.id==selection};selection=draft.widgets?.first?.id}
    func duplicate(){do{try commitArguments()}catch{message=String(describing:error);return};guard var w=selected else{return};materialize();w.id=UUID().uuidString;w.name=String(w.name.prefix(75))+" copy";if lockSurface {w.lockFrame.x+=0.02;w.lockFrame=w.lockFrame.clamped()} else {w.frame.x+=0.02;w.frame=w.frame.clamped()};draft.widgets?.append(w);selection=w.id}
    func move(_ delta:Int){materialize();guard let i=widgets.firstIndex(where:{$0.id==selection}),widgets.indices.contains(i+delta) else{return};draft.widgets?.swapAt(i,i+delta)}
    func save(){perform {try commitArguments();try ConfigurationStore(paths:RuntimePaths.current).save(self.draft);self.message="Saved. Apply to update the wallpaper."}}
    func apply(){perform {try commitArguments();try applyConfiguration(draft);message="Applied locally. Collector acknowledgement appears in Diagnostics."}}
    private func applyConfiguration(_ value:Settings)throws {
        let store=ConfigurationStore(paths:RuntimePaths.current)
        try store.save(value)
        try store.apply(value)
        delegate?.tick()
    }
    func usePreset(_ value:Settings,title:String,applyNow:Bool){
        perform {
            try commitArguments()
            try PresetLibrary().preserve(draft,before:value)
            if applyNow {try applyConfiguration(value)}
            clearArgumentBuffers()
            draft=value;selection=value.editableWidgets().first(where:{$0.desktop && $0.enabled})?.id
            lockSurface=false;section="Editor"
            message=applyNow ? "\(title) applied. Previous layouts are in My Presets.":"Editing a copy of \(title). Apply when ready."
        }
    }
    func rollback(){perform {try ConfigurationStore(paths:RuntimePaths.current).rollback();clearArgumentBuffers();selection=nil;self.draft=try Settings.read(RuntimePaths.current.effective);self.delegate?.tick();self.message="Previous applied configuration restored."}}
    func reset(){clearArgumentBuffers();draft=Settings.starter();selection=nil;message="Default settings loaded. Apply when ready."}
    func perform(_ action:()throws->Void) {do {try action()} catch {message="Could not complete action: "+String(describing:error)}}
    func chooseExecutable(){let panel=NSOpenPanel();panel.canChooseDirectories=false;panel.canChooseFiles=true;panel.message="Choose a trusted local executable. It runs as your user.";if panel.runModal() == .OK,let u=panel.url {update{$0.executable=u.path}}}
    func approve(){do {try commitArguments()}catch{message=String(describing:error);return};guard let w=selected,w.needsCommand else{return};let alert=NSAlert();alert.messageText="Allow this local command?";alert.informativeText="\(w.executable)\nArguments: \(w.arguments)\nWorking directory: \(w.expandedDirectory ?? "Default")\n\nThis program runs as your user. Output may contain private information. Lock Screen visibility is a separate choice.";alert.addButton(withTitle:"Approve");alert.addButton(withTitle:"Cancel");if alert.runModal() == .alertFirstButtonReturn {update{$0.approved=true}}}
    func importPreset(){let panel=NSOpenPanel();panel.allowedContentTypes=[.json];if panel.runModal() == .OK,let url=panel.url {perform {let value=try Settings.read(url).sanitizedImport();usePreset(value,title:"imported layout (commands disabled)",applyNow:false)}}}
    func exportPreset(){do {try commitArguments()}catch{message=String(describing:error);return};let panel=NSSavePanel();panel.allowedContentTypes=[.json];panel.nameFieldStringValue="TerminalWall-preset.json";if panel.runModal() == .OK,let url=panel.url {perform{try encodeConfig(draft).write(to:url,options:.atomic);message="Preset exported. It may contain command paths and static text."}}}
    func diagnostics()->String {
        let dir=RuntimePaths.current.directory
        let health=readSnapshot(Health.self,at:dir.appendingPathComponent("health.json"))
        let acknowledged=(try? Settings.read(dir.appendingPathComponent("collector-applied.json"))).flatMap{try? encodeConfig($0)} == (try? encodeConfig(settings))
        let btop=readSnapshot(BtopSnapshot.self,at:dir.appendingPathComponent("btop.json"))
        // Deliberately exclude paths, argv, command output, container names, environment, and raw logs.
        return "TerminalWall \(ProductInfo.version)\nmacOS \(ProcessInfo.processInfo.operatingSystemVersionString)\nArchitecture: \(MemoryLayout<Int>.size*8) bit\nLayout: \(draft.widgets == nil ? "Classic":"Widgets")\nWidgets: \(widgets.count)\nWallpaper: \(delegate?.paused == true ? "Stopped":"Running")\nCollector: \(health.map {SnapshotFreshness.isFresh($0.date,interval:3) ? "Live":"Stale"} ?? "Unavailable")\nConfiguration acknowledged: \(acknowledged)\nActive jobs: \(health?.jobs ?? 0)\nConfiguration valid: \(health?.configurationError == nil)\nClassic terminal enabled: \(settings.desktop.showBtop)\nClassic lock terminal enabled: \(settings.lockTerminalVisible)\nTerminal snapshot: \(btop.map {SnapshotFreshness.isFresh($0.date,interval:settings.terminal.refreshSeconds) ? "Live":"Stale"} ?? "Missing")\nExperimental lock integration: never enabled automatically\n"
    }
    func exportDiagnostics(){let panel=NSSavePanel();panel.nameFieldStringValue="TerminalWall-diagnostics.txt";if panel.runModal() == .OK,let url=panel.url {perform{try diagnostics().write(to:url,atomically:true,encoding:.utf8);message="Redacted diagnostics exported."}}}
    func runtimeCommand(_ arguments:[String]) {
        guard !operation,let resources=Bundle.main.resourceURL else{return};operation=true
        let runtime=resources.appendingPathComponent("Distribution/manage-installation.sh")
        if arguments.first=="install" {
            // The updater is independent of this process so replacing a running installed app is safe.
            perform {
                let parent=root.deletingLastPathComponent();try privateDirectory(parent,create:true)
                let log=parent.appendingPathComponent("installation.log")
                if !FileManager.default.fileExists(atPath:log.path) {FileManager.default.createFile(atPath:log.path,contents:nil,attributes:[.posixPermissions:0o600])}
                let handle=try FileHandle(forWritingTo:log);try handle.truncate(atOffset:0)
                let p=Process();p.executableURL=URL(fileURLWithPath:"/bin/bash");p.arguments=[runtime.path]+arguments;p.standardOutput=handle;p.standardError=handle;try p.run()
                NSApp.terminate(nil)
            }
            operation=false;return
        }
        DispatchQueue.global(qos:.utility).async {
            let r=CommandRunner.run("/bin/bash",[runtime.path]+arguments,timeout:120,limit:16384)
            DispatchQueue.main.async {self.operation=false;self.message=r.succeeded ? r.text:r.state+"\n"+r.text;if r.succeeded && arguments.first=="uninstall" {NSApp.terminate(nil)}}
        }
    }
    func sendTerminal(_ key:String?=nil){
        guard let w=selected,w.kind == .terminal,w.approved,delegate?.locked != true,let bin=findExecutable("tmux") else {message="Apply and approve this terminal first.";return}
        let candidates=settings.widgets ?? []
        guard let provider=candidates.first(where:{$0.enabled && $0.approved && $0.providerKey==w.providerKey}) else{message="Apply this terminal before sending input.";return}
        let socket=terminalSocket(for:RuntimePaths.current.directory.appendingPathComponent("tui-\(provider.id)"))
        let args=["-S",socket.path,"send-keys","-t","widget:0.0"]+(key.map{[$0]} ?? ["-l","--",terminalInput])
        DispatchQueue.global(qos:.utility).async {
            let result=CommandRunner.run(bin,args,timeout:2,cleanupDescendants:false)
            DispatchQueue.main.async {self.message=result.succeeded ? "Input sent to local TUI.":"Terminal is not running. Apply settings and check dependencies.";if key==nil {self.terminalInput=""}}
        }
    }
    func installLockHelper(){
        let a=NSAlert();a.messageText="Install optional Lock helper?";a.informativeText="This copies the LaunchServices helper only. It does not start it or add a Login Item. Experimental activation uses an undocumented Apple API and may stop working after macOS updates.";a.addButton(withTitle:"Install Helper");a.addButton(withTitle:"Cancel")
        if a.runModal() == .alertFirstButtonReturn {runtimeCommand(["install-lock-helper",Bundle.main.bundleURL.path])}
    }
    func startLockHelper(){
        let helper=root.appendingPathComponent("TerminalWall Lock v1.app")
        guard FileManager.default.fileExists(atPath:helper.path) else{message="Install the optional helper first.";return}
        let a=NSAlert();a.messageText="Start experimental Lock activation?";a.informativeText="First verify normal macOS locking and the Screen Saver. This starts the optional LaunchServices app using an undocumented Apple API. Password and Touch ID settings are unchanged. Use Emergency Stop if compatibility problems occur.";a.addButton(withTitle:"Start Experimental Helper");a.addButton(withTitle:"Cancel")
        if a.runModal() == .alertFirstButtonReturn {NSWorkspace.shared.open(helper);message="Optional helper opened. No Login Item was added. Test normal locking and authentication manually."}
    }
    func emergencyDisable(){
        let cli=root.appendingPathComponent("terminalwall")
        guard FileManager.default.isExecutableFile(atPath:cli.path) else {message="No installed Lock helper found.";return}
        operation=true;DispatchQueue.global(qos:.utility).async {
            let r=CommandRunner.run(cli.path,["lock-stop"],timeout:10)
            DispatchQueue.main.async {self.operation=false;self.message=r.succeeded ? "Experimental Lock helper stopped. Remove its Login Item in System Settings to keep it disabled at login.":r.state}
        }
    }
}
func makeManagementWindow(model:ManagementModel)->NSWindow {
    let win=NSWindow(contentRect:NSRect(x:100,y:100,width:1180,height:760),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
    win.title="TerminalWall";win.minSize=NSSize(width:960,height:650);win.isReleasedWhenClosed=false;win.contentView=NSHostingView(rootView:ManagementRoot(model:model));win.center();return win
}
struct ManagementRoot:View {
    @ObservedObject var model:ManagementModel
    let sections=["Welcome","Editor","Appearance","Presets","General","Diagnostics"]
    var body:some View {
        VStack(spacing:0){
            HSplitView {
                List(selection:$model.section){ForEach(sections,id:\.self){s in Label(s,systemImage:icon(s)).tag(s)}}.frame(minWidth:140,idealWidth:160,maxWidth:190)
                Group {
                    switch model.section {
                    case "Welcome":welcome
                    case "Editor":editor
                    case "Appearance":appearance
                    case "Presets":presets
                    case "General":general
                    default:diagnostics
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            Divider()
            HStack {
                Text(model.statusText).fontWeight(.medium)
                Text(model.message).font(.callout).foregroundStyle(.secondary).lineLimit(3).textSelection(.enabled)
                Spacer()
                if model.section == "Presets" {
                    Text("Preview only · commands and Docker stay off").font(.caption).foregroundStyle(.secondary)
                } else {
                Button("Save",action:model.save).keyboardShortcut("s",modifiers:.command).help("Save your draft without changing the wallpaper (Command-S)")
                Button("Apply",action:model.apply).keyboardShortcut(.return,modifiers:.command).buttonStyle(.borderedProminent).help("Save and hot reload the running wallpaper (Command-Return)")
                }
            }.padding(12)
        }.sheet(item:$model.builder,onDismiss:{model.builder?.cancel();model.builder=nil}) {builder in
            AddWidgetView(model:model,builder:builder)
        }
    }
    func icon(_ s:String)->String {switch s {case "Welcome":return "sparkles";case "Editor":return "rectangle.3.group";case "Appearance":return "paintpalette";case "Presets":return "square.stack";case "General":return "gearshape";default:return "waveform.path.ecg"}}
    var welcome:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22){
                HStack(spacing:18){Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:88,height:88);VStack(alignment:.leading,spacing:6){Text("Your tools, always in view.").font(.largeTitle.bold());Text("TerminalWall \(ProductInfo.version)").foregroundStyle(.secondary)}}
                Text("Turn your desktop into a live workspace. Arrange clocks, notes, metrics, terminal programs and command output using native macOS widgets.").font(.title3)
                HStack{Button("Browse Presets"){model.section="Presets"}.buttonStyle(.borderedProminent);Button("Start with a Layout",action:model.startLayout);Button("Start Empty",action:model.emptyLayout);Button("Setup Guide",action:model.showGuide)}
                Divider()
                Label("Close this window to keep the wallpaper running. Use the terminal icon in the menu bar to reopen the editor or quit.",systemImage:"menubar.rectangle").foregroundStyle(.secondary)
                Label("1. Add a widget",systemImage:"plus.rectangle").font(.headline)
                Text("Clock, date, text and system metrics work immediately. Add btop, htop, fastfetch, Docker or a local script when you need them.").foregroundStyle(.secondary)
                Label("2. Make it yours",systemImage:"slider.horizontal.3").font(.headline)
                Text("Drag to move, use the corner handle to resize, or enter precise geometry in the inspector. Desktop and Lock Screen layouts are separate.").foregroundStyle(.secondary)
                Label("3. Apply when ready",systemImage:"checkmark.circle").font(.headline)
                Text("Save keeps a draft. Apply updates the wallpaper without restarting it. Imported commands stay disabled until you review and approve them.").foregroundStyle(.secondary)
                Divider()
                Text("Screen Saver and optional Lock activation").font(.headline)
                Text("Select the native Screen Saver in macOS settings. Experimental automatic Lock activation is separate, uses an undocumented Apple API and stays disabled by default. Password and Touch ID settings remain controlled by macOS. Animation is not visible while the display is physically asleep.").foregroundStyle(.secondary)
                Button("Install or Update…"){model.section="General"}
            }.padding(32).frame(maxWidth:850,alignment:.leading)
        }
    }
    var editor:some View {
        HSplitView {
            VStack(alignment:.leading,spacing:12){
                HStack {
                    Picker("Surface",selection:$model.lockSurface){Text("Desktop").tag(false);Text("Lock Screen").tag(true)}.pickerStyle(.segmented).labelsHidden().frame(width:230)
                    Spacer()
                    Button(model.delegate?.paused == true ? "Start Wallpaper":"Stop Wallpaper"){model.delegate?.toggle()}
                }
                HStack {Text("Preview display").foregroundStyle(.secondary);Picker("Display",selection:$model.previewDisplay){ForEach(Array(NSScreen.screens.enumerated()),id:\.offset){index,screen in Text(screen.localizedName).tag(index)}}.labelsHidden()}
                WallpaperEditor(model:model).aspectRatio(model.previewSize.width/model.previewSize.height,contentMode:.fit).background(Color.black).border(Color.secondary.opacity(0.3)).accessibilityLabel("Wallpaper preview. Select a widget and drag to move. Drag the bottom right handle to resize.")
                if model.lockSurface {Text("Reserved system clock and authentication areas are shaded. Native authentication remains controlled by macOS.").font(.caption).foregroundStyle(.secondary)}
                HStack {
                    Button {model.editWidget()} label:{Label("Add Widget",systemImage:"plus")}.buttonStyle(.borderedProminent)
                    Spacer()
                    Button("Duplicate",action:model.duplicate).disabled(model.selected==nil)
                    Button("Remove",action:model.remove).disabled(model.selected==nil)
                }
                    List(selection:$model.selection){ForEach(model.widgets){w in HStack{Image(systemName:w.enabled ? "checkmark.circle":"circle");Text(w.name);Spacer();Text(w.kind.title).font(.caption).foregroundStyle(.secondary)}.tag(w.id)}}.frame(minHeight:100,maxHeight:180)
                    HStack {Button("Move Back"){model.move(-1)};Button("Move Forward"){model.move(1)};Spacer();Button("Reset Positions",action:model.resetPositions).help("Arrange widgets on the active surface without changing their content or the other surface")}
                Spacer(minLength:0)
            }.padding(16).frame(minWidth:400)
            if model.selected != nil {WidgetInspector(model:model).frame(minWidth:270,idealWidth:300,maxWidth:340)} else {VStack(spacing:12){Image(systemName:"slider.horizontal.3").font(.largeTitle);Text("Select a widget").font(.headline);Text("Choose an item in the preview or widget list to edit its content, appearance and visibility.").multilineTextAlignment(.center).foregroundStyle(.secondary)}.padding(24).frame(width:260)}
        }
    }
    var appearance:some View {
        Form {
            Section("Wallpaper") {ColorSetting(title:"Background",hex:$model.draft.theme.background);ColorSetting(title:"Foreground",hex:$model.draft.theme.foreground);ColorSetting(title:"Accent",hex:$model.draft.theme.accent);ColorSetting(title:"Muted",hex:$model.draft.theme.muted);TextField("Classic font",text:$model.draft.theme.font);TextField("Classic bold font",text:$model.draft.theme.boldFont)}
            Section("Clock and Date") {TextField("Locale",text:$model.draft.desktop.locale);TextField("Classic clock format",text:$model.draft.desktop.timeFormat);TextField("Day format",text:$model.draft.desktop.dayFormat);TextField("Date format",text:$model.draft.desktop.dateFormat)}
            Section("ANSI Palette") {
                Button("Customize 16 Colors"){model.draft.theme.ansiPalette=(0..<16).map{let c=palette($0);return String(format:"#%02X%02X%02X",c.r,c.g,c.b)}}
                if model.draft.theme.ansiPalette != nil {LazyVGrid(columns:[GridItem(.adaptive(minimum:140))]) {ForEach(0..<16,id:\.self){i in ColorSetting(title:"ANSI \(i)",hex:Binding(get:{model.draft.theme.ansiPalette?[i] ?? "#000000"},set:{model.draft.theme.ansiPalette?[i]=$0}))}};Button("Use Default Palette"){model.draft.theme.ansiPalette=nil}}
            }
        }.formStyle(.grouped)
    }
    var presets:some View {PresetGallery(model:model)}
    var general:some View {
        Form {
            Section("Runtime") {Text("TerminalWall \(ProductInfo.version)");Text("One local collector supplies every display and the Screen Saver. Changes apply without restarting the desktop.");Button("Setup Guide",action:model.showGuide);Button("Open Configuration Folder"){NSWorkspace.shared.open(RuntimePaths.current.directory)};Button("Reset Settings",action:model.reset);Button("Roll Back Applied Settings",action:model.rollback)}
            Section("Installation and Login") {
                Text("Install or upgrade the bundled runtime without requiring this source folder. Existing settings are retained and an upgrade backup is created.").foregroundStyle(.secondary)
                Button("Install / Upgrade This Build"){model.runtimeCommand(["install",Bundle.main.bundleURL.path,"--reopen"])}
                HStack{Button("Enable Launch at Login"){model.runtimeCommand(["login-on"])};Button("Disable Launch at Login"){model.runtimeCommand(["login-off"])}}
                Button("Uninstall Runtime…") {let a=NSAlert();a.messageText="Remove TerminalWall runtime?";a.informativeText="Settings are retained. Select an Apple Screen Saver and remove the optional Lock helper from Login Items first.";a.addButton(withTitle:"Uninstall");a.addButton(withTitle:"Cancel");if a.runModal() == .alertFirstButtonReturn {model.runtimeCommand(["uninstall"])}}
            }.disabled(model.operation)
            Section("Lock Screen") {
                Text("Animation cannot remain visible while a display is physically asleep. Screen Saver selection and password requirements belong to macOS. Sensitive widgets are hidden on the Lock Screen by default. Experimental automatic activation requires the separate, explicitly started LaunchServices Lock app.").foregroundStyle(.secondary)
                Button("Open Screen Saver Settings"){NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension")!)}
                Button("Install Optional Lock Helper…",action:model.installLockHelper);Button("Start Experimental Lock Activation…",action:model.startLockHelper);Button("Emergency Stop Experimental Lock Integration",action:model.emergencyDisable).disabled(model.operation)
            }
        }.formStyle(.grouped)
    }
    var diagnostics:some View {
        VStack(alignment:.leading,spacing:16){Text("Diagnostics").font(.title2);Text(model.diagnostics()).font(.system(.body,design:.monospaced)).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading);Text("Export excludes command output, container names, paths, environment variables and raw logs.").foregroundStyle(.secondary);Button("Export Diagnostics…",action:model.exportDiagnostics);Button("Open Local Logs Folder"){NSWorkspace.shared.open(root)};Spacer()}.padding(24)
    }
}
struct ColorSetting:View {
    let title:String
    @Binding var hex:String
    var body:some View {ColorPicker(title,selection:Binding(get:{Color(nsColor:widgetColor(hex))},set:{c in if let v=NSColor(c).usingColorSpace(.sRGB){hex=String(format:"#%02X%02X%02X",Int((v.redComponent*255).rounded()),Int((v.greenComponent*255).rounded()),Int((v.blueComponent*255).rounded()))}}),supportsOpacity:false)}
}
struct WidgetInspector:View {
    @ObservedObject var model:ManagementModel

    var body:some View {
        ScrollView {
            if let w=model.selected {
                Form {
                    Section("Widget") {TextField("Name",text:model.binding(\.name));Toggle("Enabled",isOn:model.binding(\.enabled));Toggle("Desktop",isOn:model.binding(\.desktop));Toggle("Lock Screen (may expose private output)",isOn:model.binding(\.lock))}
                    Section("Layout — Normalized Coordinates") {
                        geometry("X",\.x);geometry("Y",\.y);geometry("Width",\.width);geometry("Height",\.height)
                        Text("Use arrow keys on the preview to move; Shift + arrows resizes.").font(.caption)
                    }
                    Section("Appearance") {
                        TextField("Font",text:model.binding(\.font));number("Font size",\.fontSize);ColorSetting(title:"Foreground",hex:model.binding(\.foreground));ColorSetting(title:"Background",hex:model.binding(\.background));Slider(value:model.binding(\.opacity),in:0...1){Text("Opacity")};number("Padding",\.padding);Picker("Alignment",selection:model.binding(\.alignment)){ForEach(["left","center","right"],id:\.self){Text($0.capitalized).tag($0)}};ColorSetting(title:"Border",hex:model.binding(\.borderColor));number("Border width",\.borderWidth);number("Corner radius",\.cornerRadius)
                    }
                    Section("Content") {
                        if w.kind == .text {TextEditor(text:model.binding(\.text)).frame(height:90)}
                        if [.clock,.date].contains(w.kind) {
                            let graphic:WidgetPresentation = w.kind == .clock ? .dial:.month
                            Toggle(w.kind == .clock ? "Analogue dial":"Month calendar",isOn:Binding(get:{w.presentation == graphic},set:{on in model.update{$0.presentation=on ? graphic:.adaptive}}))
                            if w.presentation != graphic {TextField("Date format",text:model.binding(\.format))}
                        }
                        if w.needsCommand {
                            Button("Edit & Test Command…"){model.editWidget(w)}
                            Text(w.executable).lineLimit(2).textSelection(.enabled)
                            if let hint=model.dependencyMessage {Text(hint).foregroundStyle(.secondary)}
                            if !w.approved {Button("Review and Approve…",action:model.approve)}
                            if w.kind == .terminal && w.approved {
                                TextField("Terminal input",text:$model.terminalInput).onSubmit{model.sendTerminal()}
                                HStack{Button("Send"){model.sendTerminal()};Button("Enter"){model.sendTerminal("Enter")};Button("Escape"){model.sendTerminal("Escape")}}
                            }
                        }
                        if ![WidgetKind.clock,.date,.text].contains(w.kind) {
                            number("Refresh (seconds)",\.refreshSeconds)
                        }
                    }
                }.formStyle(.grouped).onAppear{loadArguments(w)}.onChange(of:w.id){_,_ in loadArguments(w)}
            }
        }
    }
    func loadArguments(_ w:Widget){model.prepareArguments(w)}
    func number(_ title:String,_ key:WritableKeyPath<Widget,Double>)->some View {TextField(title,value:model.binding(key),format:.number)}
    func geometry(_ title:String,_ key:WritableKeyPath<LayoutRect,Double>)->some View {TextField(title,value:Binding(get:{let w=model.selected ?? Widget();return (model.lockSurface ? w.lockFrame:w.frame)[keyPath:key]},set:{v in model.update{w in if model.lockSurface {w.lockFrame[keyPath:key]=v;w.lockFrame=w.lockFrame.clamped()}else{w.frame[keyPath:key]=v;w.frame=w.frame.clamped()}}}),format:.number)}
}
struct WallpaperEditor:NSViewRepresentable {
    @ObservedObject var model:ManagementModel
    func makeNSView(context:Context)->EditorSurface {let v=EditorSurface();v.model=model;model.canvas=v;return v}
    func updateNSView(_ nsView:EditorSurface,context:Context){nsView.model=model;if let w=model.selected {let f=model.lockSurface ? w.lockFrame:w.frame;nsView.setAccessibilityValue("\(w.name): X \(f.x), Y \(f.y), width \(f.width), height \(f.height)")};nsView.needsDisplay=true}
}
final class EditorSurface:NSView {
    weak var model:ManagementModel?
    private var measured=[String:NSRect]()
    private var resizeScale=NSSize(width:1,height:1)
    var initialPoint=NSPoint.zero,initialFrame=LayoutRect(),resizing=false
    override var isFlipped:Bool {true}
    override var acceptsFirstResponder:Bool {true}
    override init(frame:NSRect){super.init(frame:frame);setAccessibilityElement(true);setAccessibilityRole(.group);setAccessibilityLabel("Wallpaper editor. Use the widget list to select an item, then arrow keys to move. Shift arrow keys resize.")}
    required init?(coder:NSCoder){fatalError("Not supported")}
    override func draw(_ dirtyRect:NSRect){
        guard let model=model else{return}
        let preview:NSView
        let old=settings
        settings=model.draft
        defer{settings=old}
        let size=model.previewSize
        let snapshot=model.draft.widgets==nil ? nil:model.editorSnapshot(applied:old)
        if model.draft.widgets != nil {let v=WidgetWallpaperView(frame:NSRect(origin:.zero,size:size));v.configuration=model.draft;v.snapshot=snapshot;v.lockSurface=model.lockSurface;preview=v}
        else if model.lockSurface {
            let v=MonitorView(frame:NSRect(origin:.zero,size:size));v.frameData=model.delegate?.frameData;v.fresh=v.frameData.map{SnapshotFreshness.isFresh($0.date,interval:model.draft.terminal.refreshSeconds)} ?? false
            let d=model.delegate?.dockerSnapshot;v.boxes=d?.boxes ?? [];v.dockerState=d?.state ?? "Waiting for collector";v.dockerUpdated=d?.date;preview=v
        } else {let v=DesktopView(frame:NSRect(origin:.zero,size:size));model.delegate?.populate(v);preview=v}
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.cgContext.scaleBy(x:bounds.width/size.width,y:bounds.height/size.height)
        preview.draw(preview.bounds)
        NSGraphicsContext.restoreGraphicsState()
        measured.removeAll(keepingCapacity:true)
        for w in model.widgets {
            guard let role=w.classicRole,w.presentation != .dial else{continue}
            let raw=(preview as? WidgetWallpaperView)?.resolved[w.id] ?? (preview as? DesktopView)?.regions[role] ?? (preview as? MonitorView)?.regions[role]
            if let r=raw {
                let sx=bounds.width/size.width,sy=bounds.height/size.height
                measured[w.id]=NSRect(x:r.minX*sx,y:r.minY*sy,width:r.width*sx,height:r.height*sy)
            }
        }
        if model.lockSurface {NSColor.black.withAlphaComponent(0.5).setFill();NSRect(x:0,y:0,width:bounds.width,height:bounds.height*0.2).fill();NSRect(x:0,y:bounds.height*0.88,width:bounds.width,height:bounds.height*0.12).fill()}
        if let w=model.selected,w.enabled,(model.lockSurface ? w.lock:w.desktop) {let r=measured[w.id] ?? rect(model.lockSurface ? w.lockFrame:w.frame);NSColor.controlAccentColor.setStroke();let path=NSBezierPath(rect:r);path.lineWidth=2;path.stroke();NSColor.controlAccentColor.setFill();NSRect(x:r.maxX-8,y:r.maxY-8,width:8,height:8).fill()}
    }
    func rect(_ f:LayoutRect)->NSRect {NSRect(x:bounds.width*f.x,y:bounds.height*f.y,width:bounds.width*f.width,height:bounds.height*f.height)}
    override func mouseDown(with event:NSEvent){
        guard let model=model else{return};window?.makeFirstResponder(self);initialPoint=convert(event.locationInWindow,from:nil)
        if let w=model.widgets.reversed().filter({$0.enabled && (model.lockSurface ? $0.lock:$0.desktop)}).first(where:{(measured[$0.id] ?? rect(model.lockSurface ? $0.lockFrame:$0.frame)).contains(initialPoint)}) {model.selection=w.id;initialFrame=model.lockSurface ? w.lockFrame:w.frame;let r=measured[w.id] ?? rect(initialFrame)
            resizeScale=NSSize(width:rect(initialFrame).width/max(1,r.width),height:rect(initialFrame).height/max(1,r.height))
            resizing=initialPoint.x>r.maxX-14 && initialPoint.y>r.maxY-14}
        else {model.selection=nil}
    }
    override func mouseDragged(with event:NSEvent){
        guard let model=model,model.selected != nil,bounds.width>0,bounds.height>0 else{return};let point=convert(event.locationInWindow,from:nil),dx=(point.x-initialPoint.x)/bounds.width,dy=(point.y-initialPoint.y)/bounds.height
        var f=initialFrame;if resizing {f.width+=dx*resizeScale.width;f.height+=dy*resizeScale.height}else{f.x+=dx;f.y+=dy};f=f.clamped();model.update{if model.lockSurface {$0.lockFrame=f}else{$0.frame=f}}
    }
    override func keyDown(with event:NSEvent){
        guard let model=model,model.selected != nil else{super.keyDown(with:event);return}
        let delta=0.005,resize=event.modifierFlags.contains(.shift)
        guard [123,124,125,126].contains(event.keyCode) else{super.keyDown(with:event);return}
        model.update {w in var f=model.lockSurface ? w.lockFrame:w.frame;let dx=event.keyCode==123 ? -delta:event.keyCode==124 ? delta:0,dy=event.keyCode==126 ? -delta:event.keyCode==125 ? delta:0
            if resize {f.width+=dx;f.height+=dy}else{f.x+=dx;f.y+=dy};f=f.clamped();if model.lockSurface {w.lockFrame=f}else{w.frame=f}}
    }
}
