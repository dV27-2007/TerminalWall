import SwiftUI
import AppKit

struct TrialPreview:NSViewRepresentable {
    var item:Widget
    var result:CommandResult?
    var background:String
    var now:Date
    func makeNSView(context:Context)->WidgetWallpaperView {WidgetWallpaperView()}
    func updateNSView(_ view:WidgetWallpaperView,context:Context) {
        var w=item
        w.enabled=true;w.desktop=true;w.classicRole=nil;w.approved=true
        w.frame=LayoutRect(x:0,y:0,width:1,height:1)
        if w.presentation == .adaptive {w.presentation=nil}
        var s=Settings()
        s.theme.background=background
        let sample:CommandResult?
        switch w.kind {
        case .cpu,.memory,.disk,.battery:sample=SystemReadings.sample(w.kind)
        case .metrics:sample=CommandResult(text:MetricSampler.sample(),state:"Live",succeeded:true)
        case .docker:sample=CommandResult(text:"Local engines are checked after Apply.",state:"Preview",succeeded:true)
        default:sample=result
        }
        if w.needsCommand && sample==nil {w.kind = .text;w.text="Test Command to preview real output.";w.fontSize=14}
        w.refreshSeconds=3600
        s.widgets=[w];view.configuration=s
        view.snapshot=sample.map{WidgetSnapshot(date:Date(),samples:[w.id:WidgetSample(date:Date(),text:$0.text,state:$0.state,providerKey:w.providerKey)],configuration:"trial")}
        view.needsDisplay=true
    }
}

struct AddWidgetView:View {
    @ObservedObject var model:ManagementModel
    @ObservedObject var builder:WidgetBuilder
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(spacing:0){
            HStack {
                Text(builder.editing ? "Edit Command":"Add Widget").font(.title2.bold())
                Spacer()
                Label(model.lockSurface ? "Lock Screen":"Desktop",systemImage:model.lockSurface ? "lock":"desktopcomputer").foregroundStyle(.secondary)
            }.padding(18)
            Divider()
            HStack(spacing:0){
                if !builder.editing {library.frame(width:208);Divider()}
                VStack(alignment:.leading,spacing:10){
                    Text(builder.kindName).font(.headline)
                    if builder.item.needsCommand {
                        Text(builder.currentResult.map{r in r.exitCode.map{"Exit \($0)"} ?? r.state} ?? (builder.running ? "Testing…":"Only approved commands run.")).foregroundStyle(.secondary).font(.callout)
                    }
                    TimelineView(.periodic(from:.now,by:[WidgetKind.clock,.cpu].contains(builder.item.kind) ? 1:5)){context in
                        TrialPreview(item:builder.item,result:builder.currentResult,background:model.draft.theme.background,now:context.date)
                    }
                        .frame(height:builder.item.kind == .terminal ? 190:120).clipShape(RoundedRectangle(cornerRadius:10))
                        .accessibilityLabel("Widget preview")
                    if let r=builder.currentResult,!r.text.isEmpty {
                        DisclosureGroup("Full output"){ScrollView{Text(parseANSI(r.text).map{$0.map(\.text).joined()}.joined(separator:"\n")).font(.system(.caption,design:.monospaced)).textSelection(.enabled)}.frame(height:70)}
                    }
                    Form {
                        Section {
                            TextField("Name",text:$builder.item.name)
                            if builder.item.needsCommand {commandFields}
                            else {content}
                        }
                        Section {
                            if ![WidgetKind.text,.clock,.date].contains(builder.item.kind) {
                                number("Refresh (seconds)",$builder.item.refreshSeconds)
                            }
                            if builder.item.needsCommand {
                                number(builder.item.kind == .terminal ? "Test timeout (seconds)":"Timeout (seconds)",$builder.item.timeoutSeconds)
                                TextField("Output limit (bytes)",value:$builder.item.outputLimit,format:.number)
                                if builder.item.kind == .terminal {
                                    TextField("Columns",value:$builder.item.columns,format:.number)
                                    TextField("Rows",value:$builder.item.rows,format:.number)
                                }
                            }
                            DisclosureGroup("Appearance") {
                                if builder.item.presentation != .dial {
                                    TextField("Font",text:$builder.item.font)
                                    number("Font size",$builder.item.fontSize)
                                    Picker("Alignment",selection:$builder.item.alignment){
                                        ForEach(["left","center","right"],id:\.self){Text($0.capitalized).tag($0)}
                                    }
                                }
                                ColorSetting(title:"Text",hex:$builder.item.foreground)
                                ColorSetting(title:"Background",hex:$builder.item.background)
                                Slider(value:$builder.item.opacity,in:0...1){Text("Opacity")}
                            }
                        }
                    }.formStyle(.grouped)
                }.padding(16)
            }
            Divider()
            HStack {
                if builder.item.needsCommand {
                    if builder.running {Button("Stop",action:builder.cancel);ProgressView().controlSize(.small)}
                    else {Button("Test Command",action:builder.test)}
                }
                Text(builder.notice).foregroundStyle(.orange).font(.callout).lineLimit(3).textSelection(.enabled)
                Spacer()
                Button("Cancel"){builder.cancel();dismiss()}.keyboardShortcut(.cancelAction)
                Button(builder.editing ? "Save Changes":"Add to Layout"){
                    do {
                        if let value=try builder.confirm(builder.candidate(),testing:false) {
                            model.accept(value);dismiss()
                        }
                    } catch {builder.notice=String(describing:error)}
                }.buttonStyle(.borderedProminent).disabled(builder.running)
            }.padding(16)
        }.frame(width:builder.editing ? 670:836,height:min(735,(NSScreen.main?.visibleFrame.height ?? 850)-90))
        .onDisappear{builder.cancel()}
    }
    private var library:some View {
        List(selection:Binding(get:{builder.kindName},set:{if !$0.isEmpty {builder.choose($0)}})){
            ForEach(Array(WidgetBuilder.choices.enumerated()),id:\.offset) {index,choice in
                if [0,5,11].contains(index) {Text(index==0 ? "Essentials":index==5 ? "System":"Programs").font(.caption.bold()).foregroundStyle(.secondary).padding(.top,6)}
                Label(choice.0,systemImage:choice.2 == .month ? "calendar":choice.2 == .dial ? "clock":choice.0=="Custom Script" ? "doc.text":choice.1.symbol)
                    .tag(choice.0).padding(.vertical,3)
            }
        }.listStyle(.sidebar)
    }
    @ViewBuilder private var content:some View {
        switch builder.item.kind {
        case .text:TextEditor(text:$builder.item.text).frame(minHeight:88)
        case .clock,.date:
            if builder.item.presentation == nil {TextField("Format",text:$builder.item.format)}
            else {Text(builder.item.presentation == .dial ? "Local time with a second hand.":"Current month, Monday first.")}
        default:Text(builder.item.kind.summary).foregroundStyle(.secondary)
        }

    }
    @ViewBuilder private var commandFields:some View {
        if !builder.editing {
            Menu("Command templates"){
                ForEach(CommandTemplate.all){template in Button(template.title){builder.use(template)}}
            }
            if let t=CommandTemplate.all.first(where:{$0.title==builder.template}) {Text(t.help).foregroundStyle(.secondary)}
        }
        if builder.item.classicRole==nil {
            Picker("Execution",selection:$builder.item.kind) {
                Text("Periodic command").tag(WidgetKind.command)
                Text("Terminal · tmux").tag(WidgetKind.terminal)
            }
        }
        Picker("Input",selection:Binding(get:{builder.mode},set:builder.changeMode)){
            ForEach(WidgetBuilder.Mode.allCases,id:\.self){m in Text(m.rawValue).tag(m)}
        }.pickerStyle(.segmented)
        switch builder.mode {
        case .simple:
            TextField("Command",text:$builder.line,prompt:Text(builder.item.kind == .terminal ? "btop":"df -h"))
            Text("Quotes group arguments. No shell expansion.").font(.caption).foregroundStyle(.secondary)
        case .advanced:
            HStack{TextField("Executable",text:$builder.item.executable);Button("Choose…"){builder.pickFile("program")}}
            ForEach(builder.item.arguments.indices,id:\.self){i in
                HStack {
                    TextField("Argument \(i+1)",text:Binding(get:{builder.item.arguments.indices.contains(i) ? builder.item.arguments[i]:""},set:{if builder.item.arguments.indices.contains(i){builder.item.arguments[i]=$0}}))
                    Button{builder.item.arguments.remove(at:i)}label:{Image(systemName:"minus.circle")}.accessibilityLabel("Remove argument")
                }
            }
            Button("Add Argument"){builder.item.arguments.append("")}.disabled(builder.item.arguments.count>=64)
        case .shell:
            Text("Explicit Bash mode · shell operators can change files and start programs.").foregroundStyle(.orange)
            TextField("Bash expression",text:$builder.shell)
        }
        if builder.kindName=="Custom Script" && builder.mode != .shell {Button("Choose Script…"){builder.pickFile("script")}}
        HStack {
            TextField("Working directory",text:Binding(get:{builder.item.workingDirectory ?? ""},set:{builder.item.workingDirectory=$0.isEmpty ? nil:$0}),prompt:Text("Optional"))
            Button("Choose…"){builder.pickFile("directory")}
        }
    }
    private func number(_ label:String,_ value:Binding<Double>)->some View {TextField(label,value:value,format:.number)}
}
