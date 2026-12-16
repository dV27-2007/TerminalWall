import AppKit
import SwiftUI

struct Preset:Identifiable {
    let id:String,title:String,categories:[String],value:Settings
    static let filters=["All","Minimal","Terminal","Developer","System Monitoring","Dark","Light","My Presets"]
    static let catalog:[(String,String,[String])]=[
        ("midnight","Midnight",["Dark","System Monitoring"]),
        ("nord-workspace","Nord Workspace",["Dark","Minimal"]),
        ("paper","Paper",["Light","Minimal"]),
        ("tokyo-night","Tokyo Night",["Dark","System Monitoring"]),
        ("amber-terminal","Amber Terminal",["Terminal","Dark","System Monitoring"]),
        ("catppuccin-mocha","Catppuccin Mocha",["Dark","Minimal"]),
        ("developer-dashboard","Developer Dashboard",["Developer","Dark","Terminal","System Monitoring"]),
        ("devops-command-center","DevOps Command Center",["Developer","Dark","System Monitoring"]),
        ("minimal-time","Minimal Time",["Minimal","Dark"]),
        ("carbon","Carbon",["Dark","Terminal","System Monitoring"]),
        ("monochrome","Monochrome",["Dark","Minimal"]),
        ("focus","Focus",["Minimal","Light"]),
        ("starter","Starter",["Dark","System Monitoring"]),
        ("classic","Classic",["Dark","Terminal","System Monitoring"]),
        ("amber","Amber",["Dark","Terminal"]),
        ("wide","Wide",["Dark","Terminal"]),
        ("minimal","Minimal",["Minimal","Dark","Terminal"]),
        ("privacy","Privacy",["Dark","Terminal"]),
        ("blank","Blank",["Minimal","Dark"])
    ]
    static func bundled(in folder:URL)throws->[Preset] {
        try catalog.map {key,title,groups in
            let value=try Settings.read(folder.appendingPathComponent(key+".json"))
            return Preset(id:key,title:title,categories:groups,value:value)
        }
    }
    var privateOutput:Bool {
        if let widgets=value.widgets {return widgets.contains{$0.enabled && $0.lock && ($0.needsCommand || $0.kind == .docker)}}
        return value.lockTerminalVisible || value.lock.showDocker
    }
    var blankLock:Bool {
        if let widgets=value.widgets {return !widgets.contains{$0.enabled && $0.lock}}
        return !value.lock.showTitle && !value.lockTerminalVisible && !value.lock.showDocker
    }
}

// Only private, validated configurations live here. Never use a title as a path.
struct PresetLibrary {
    let folder:URL
    init(paths:RuntimePaths = .current){folder=paths.directory.appendingPathComponent("my-presets")}
    func save(_ value:Settings,title:String)throws {
        let name=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty && name.count<=64 else {throw ConfigError("Choose a name with 1–64 characters.")}
        try privateDirectory(folder,create:true)
        let safe=String(name.map { $0 == "/" || $0 == ":" || $0.isNewline ? "-":$0 })
        guard safe.utf8.count<=200 else{throw ConfigError("Choose a shorter name.")}
        let url=folder.appendingPathComponent(UUID().uuidString+" "+safe+".json")
        try atomicPrivateWrite(encodeConfig(value),to:url)
    }
    func contents()throws->[Preset] {
        guard FileManager.default.fileExists(atPath:folder.path) else{return []}
        try privateDirectory(folder)
        let urls=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.contentModificationDateKey,.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        return urls.compactMap {url -> (Date,Preset)? in
            guard url.pathExtension=="json",
                  let props=try? url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey,.contentModificationDateKey]),
                  props.isRegularFile == true, props.isSymbolicLink == false, (props.fileSize ?? Int.max)<=512000,
                  let config=try? Settings.read(url) else{return nil}
            let name=url.deletingPathExtension().lastPathComponent
            let label=UUID(uuidString:String(name.prefix(36))) == nil ? name:String(name.dropFirst(37))
            return (props.contentModificationDate ?? .distantPast,Preset(id:url.lastPathComponent,title:label,categories:["My Presets"],value:config))
        }.sorted{$0.0>$1.0}.map{$0.1}
    }
    func preserve(_ draft:Settings,before next:Settings,paths:RuntimePaths = .current)throws {
        var seen:Set<Data>=[try encodeConfig(next)]
        let stamp=Date().formatted(date:.abbreviated,time:.standard)
        func keep(_ value:Settings,_ label:String)throws {
            if seen.insert(try encodeConfig(value)).inserted {try save(value,title:label+" · "+stamp)}
        }
        try keep(draft,"Draft")
        for (url,name) in [(paths.config,"Saved"),(paths.applied,"Wallpaper")] where FileManager.default.fileExists(atPath:url.path) {
            try keep(Settings.read(url),name)
        }
    }
}

struct PresetDependencies {
    static func terminalHint(_ s:Settings)->String? {
        guard s.desktop.showBtop || s.lockTerminalVisible else{return nil}
        if findExecutable("tmux")==nil {return "Missing tmux · brew install tmux"}
        if !s.terminal.isCustom && findExecutable("btop")==nil {return "Missing btop · brew install btop"}
        if s.terminal.isCustom,let path=s.terminal.executable,!FileManager.default.isExecutableFile(atPath:NSString(string:path).expandingTildeInPath) {return "Choose an installed executable in Editor"}
        return nil
    }
    static func notes(_ s:Settings,lookup:(String)->String? = findExecutable,
                      installed:(String)->Bool = FileManager.default.isExecutableFile(atPath:),
                      dockerPath:()->String? = dockerExecutable)->[String] {
        var tips=[String]()
        func tool(_ name:String) {
            let note=lookup(name)==nil ? "Missing \(name) · brew install \(name)":"\(name) installed"
            if !tips.contains(note){tips.append(note)}
        }
        let widgets=s.widgets ?? []
        if s.widgets == nil && (s.desktop.showBtop || s.lockTerminalVisible) {
            tool("tmux")
            if !s.terminal.isCustom {tool("btop")}
            else if let path=s.terminal.executable {tips.append(installed(NSString(string:path).expandingTildeInPath) ? "Terminal executable found":"Choose an installed terminal executable.")}
        }
        for w in widgets where w.needsCommand {
            if w.kind == .terminal {tool("tmux")}
            let path=NSString(string:w.executable).expandingTildeInPath
            let name=URL(fileURLWithPath:path).lastPathComponent
            let hint=["btop","htop","fastfetch"].contains(name) ? "brew install "+name+" or change path":"choose a local executable"
            let state=installed(path) ? "found":"missing · "+hint
            let approval=w.approved ? "approved":"needs approval"
            tips.append("\(w.name) · \(state) · \(w.enabled ? approval:"off, enable in Editor and review")")
        }
        if widgets.contains(where:{$0.kind == .docker}) || (s.widgets == nil && ((s.desktop.showDocker && !s.desktopCustomPanel) || s.lock.showDocker)) {
            tips.append(dockerPath()==nil ? "Docker CLI missing · install Docker Desktop and start a local engine.":"Docker CLI found · local engine checked only after Apply.")
        }
        return tips
    }
}

// Gallery rendering never requests collector work, accesses a user's snapshots or runs an executable.
final class PresetSurface:NSView {
    var value=Settings(),lock=false
    override var isFlipped:Bool {true}
    override func draw(_ dirtyRect:NSRect) {
        guard bounds.width>0,bounds.height>0 else{return}
        let old=settings
        settings=value
        settings.desktop.showHost=false
        NSGraphicsContext.saveGraphicsState()
        defer {NSGraphicsContext.restoreGraphicsState();settings=old}
        let scale=bounds.width/1440
        let frame=NSRect(x:0,y:0,width:1440,height:bounds.height/scale)
        NSGraphicsContext.current?.cgContext.scaleBy(x:scale,y:scale)
        if let widgets=value.widgets {
            let view=WidgetWallpaperView(frame:frame)
            view.configuration=settings;view.lockSurface=lock;view.previewOnly=true
            var samples=[String:WidgetSample]()
            for w in widgets where w.enabled && (lock ? w.lock:w.desktop) {
                guard w.classicRole==nil,[.metrics,.docker,.terminal,.command].contains(w.kind) else{continue}
                let text=w.kind == .metrics ? MetricSampler.sample():"Preview · provider off"
                samples[w.id]=WidgetSample(date:Date(),text:text,state:"Preview",providerKey:w.providerKey)
            }
            view.snapshot=WidgetSnapshot(date:Date(),samples:samples,configuration:"preview")
            view.draw(frame)
        } else if lock {
            let view=MonitorView(frame:frame);view.fallback="Preview · providers off";view.draw(frame)
        } else {
            let view=DesktopView(frame:frame);view.terminalNotice="Preview · providers off";view.draw(frame)
        }
    }
}
struct PresetImage:NSViewRepresentable {
    let preset:Preset,lock:Bool
    func makeNSView(context:Context)->PresetSurface {PresetSurface()}
    func updateNSView(_ view:PresetSurface,context:Context){
        view.value=preset.value;view.lock=lock;view.needsDisplay=true
    }
}

struct PresetGallery:View {
    @ObservedObject var model:ManagementModel
    @State private var entries=[Preset]()
    @State private var filter="All"
    @State private var selected:Preset?
    @State private var lock=false
    @State private var naming=false
    @State private var name=""
    private func load(){
        model.perform {
            guard let root=Bundle.main.resourceURL else{throw ConfigError("Preset resources unavailable")}
            entries=try Preset.bundled(in:root.appendingPathComponent("Runtime/presets"))
            entries+=try PresetLibrary().contents()
        }
    }
    private func preview(_ entry:Preset)->some View {
        PresetImage(preset:entry,lock:lock).aspectRatio(1.6,contentMode:.fit)
            .clipShape(RoundedRectangle(cornerRadius:10))
            .accessibilityLabel(entry.title+(lock ? " Lock Screen":" desktop"))
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                if let selected {
                    Button {self.selected=nil} label:{Image(systemName:"chevron.left")}.accessibilityLabel("Back to gallery")
                    Text(selected.title).font(.title2.bold()).lineLimit(1)
                } else {Text("Preset Gallery").font(.title.bold())}
                Spacer()
                Picker("Preview",selection:$lock){Text("Desktop").tag(false);Text("Lock Screen").tag(true)}
                    .pickerStyle(.segmented).labelsHidden().frame(width:218)
            }
            if let selected {
                detail(selected)
            } else {
                HStack {
                    Picker("Category",selection:$filter) {
                        ForEach(Preset.filters,id:\.self) {Text($0).tag($0)}
                    }.frame(width:218)
                    Spacer()
                    Button("Import…",action:model.importPreset)
                    Button("Export Draft…",action:model.exportPreset)
                    Button("Save Draft as Preset…"){name="";naming=true}
                }
                if filter=="My Presets" && !entries.contains(where:{$0.categories.contains(filter)}) {
                    ContentUnavailableView("No saved presets",systemImage:"square.stack",description:Text("Use Save Draft as Preset to keep a layout here."))
                } else {
                    ScrollView {
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:238),spacing:18)],spacing:23) {
                            ForEach(entries.filter{filter=="All" || $0.categories.contains(filter)}) {entry in
                                Button {selected=entry} label:{
                                    VStack(alignment:.leading,spacing:8){
                                        preview(entry)
                                        HStack{
                                            Text(entry.title).font(.headline).lineLimit(1)
                                            Spacer()
                                            if lock && entry.blankLock {Text("Hidden").font(.caption).foregroundStyle(.secondary)}
                                            if lock && entry.privateOutput {Image(systemName:"exclamationmark.triangle").foregroundStyle(.orange)}
                                            Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityLabel("Preview "+entry.title)
                            }
                        }.padding(4)
                    }
                }
            }
        }.padding(24).onAppear(perform:load)
        .alert("Save to My Presets",isPresented:$naming) {
            TextField("Preset name",text:$name)
            Button("Cancel",role:.cancel){}
            Button("Save"){
                model.perform{
                    try model.commitArguments()
                    try PresetLibrary().save(model.draft,title:name)
                    filter="My Presets";load();model.message="Saved a private copy of the editor draft."
                }
            }
        }
    }
    private func detail(_ entry:Preset)->some View {
        let notes=PresetDependencies.notes(entry.value)
        return VStack(alignment:.leading,spacing:12){
            preview(entry).frame(maxWidth:.infinity,maxHeight:.infinity)
            if lock && entry.blankLock {Text("All Lock Screen widgets are hidden.").foregroundStyle(.secondary)}
            if entry.privateOutput {Label("This preset shows provider output on Lock Screen. Review visibility before applying.",systemImage:"exclamationmark.triangle").foregroundStyle(.orange)}
            if notes.isEmpty {Label("No extra tools required",systemImage:"checkmark.circle").foregroundStyle(.secondary)}
            else {
                ScrollView {Text(notes.joined(separator:"\n")).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)}
                    .frame(height:min(92,CGFloat(notes.count)*22+8))
            }
            HStack {
                Text("Previous layouts are saved in My Presets.").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Edit a Copy"){model.usePreset(entry.value,title:entry.title,applyNow:false)}
                Button("Apply Preset"){model.usePreset(entry.value,title:entry.title,applyNow:true)}.buttonStyle(.borderedProminent)
            }
        }
    }
}
