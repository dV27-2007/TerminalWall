import Foundation
import AppKit

@main struct ManagementTests {
    static func expect(_ value:Bool,_ name:String){if !value {fatalError(name)}}
    static func tryData(_ url:URL)->Data? {try? Data(contentsOf:url)}
    static func main() throws {
        _=NSApplication.shared
        try privateDirectory(RuntimePaths.current.directory,create:true)
        let delegate=Delegate();let model=ManagementModel(delegate:delegate);delegate.model=model
        model.draft=Settings();model.draft.desktop.showBtop=true;expect(model.widgets.last?.classicRole == .heading,"private Lock heading preserved");model.draft.lock.showBtop=true;model.convert()
        expect(model.widgets.count==3,"classic conversion")
        model.add(.text);expect(model.widgets.count==4,"library add")
        let id=model.selection;model.update{$0.text="native preview";$0.frame=LayoutRect(x:0.2,y:0.3,width:0.4,height:0.2)}
        expect(model.selected?.text=="native preview","inspector property")
        model.duplicate();expect(model.widgets.count==5 && model.selection != id,"duplicate new ID")
        let copied=model.selection;model.move(-1);expect(model.widgets[3].id==copied,"paint order")
        model.remove();expect(model.widgets.count==4,"remove")
        model.add(.command);model.update{$0.executable="/usr/bin/printf";$0.arguments=["%s","literal"]};model.update{$0.approved=true}
        expect(model.selected?.approved==true,"explicit approval persists")
        model.update{$0.fontSize=22};expect(model.selected?.approved==true,"style change keeps approval")
        model.update{$0.arguments=["changed"]};expect(model.selected?.approved==false,"argv change revokes approval")
        model.save();expect(FileManager.default.fileExists(atPath:configURL.path),"native save")
        let saved=try Settings.read(configURL);expect(saved.widgets?.count==5,"saved widgets")
        model.prepareArguments(model.selected!);model.apply();expect(FileManager.default.fileExists(atPath:RuntimePaths.current.applied.path),"native apply")
        let savedBytes=try Data(contentsOf:configURL)
        let object=try JSONSerialization.jsonObject(with:savedBytes)
        try JSONSerialization.data(withJSONObject:object,options:[.prettyPrinted,.sortedKeys]).write(to:RuntimePaths.current.applied)
        expect(!model.dirty,"equivalent JSON formatting is applied")
        model.argumentText="[invalid";let appliedBefore=try Data(contentsOf:RuntimePaths.current.applied);model.apply()
        expect(tryData(RuntimePaths.current.applied)==appliedBefore,"invalid arguments cannot apply")
        model.argumentText="[\"--version\"]";model.save();expect(model.selected?.arguments==["--version"],"save commits argument buffer")
        expect(model.selected?.approved==false,"argument buffer revokes approval")
        model.add(.command);let firstCommand=model.selection!;model.argumentText="[\"first buffer\"]"
        model.add(.command);model.argumentText="[\"second buffer\"]";try model.commitArguments()
        expect(model.widgets.first(where:{$0.id==firstCommand})?.arguments==["first buffer"],"selection changes retain argument buffers")
        model.startLayout();expect(model.widgets.count==4 && !model.widgets.contains(where:{$0.needsCommand || $0.lock}),"starter requires no executable and hides Lock output")
        let beforeReset=model.widgets;model.lockSurface=false;model.resetPositions()
        expect(model.widgets.map(\.id)==beforeReset.map(\.id) && model.widgets.map(\.lockFrame)==beforeReset.map(\.lockFrame),"reset positions preserves identities and other surface")
        model.emptyLayout();expect(model.widgets.isEmpty,"explicit empty layout")
        model.startLayout()
        let view=WidgetWallpaperView(frame:NSRect(x:0,y:0,width:900,height:600));view.configuration=model.draft
        let window=NSWindow(contentRect:view.frame,styleMask:.borderless,backing:.buffered,defer:false);window.contentView=view
        expect(view.bitmapImageRepForCachingDisplay(in:view.bounds) != nil,"native drawable preview")
        let diagnostics=model.diagnostics();expect(!diagnostics.contains("/Users/") && !diagnostics.contains("literal") && !diagnostics.contains("SSH_AUTH"),"diagnostics redaction")
        let paths=RuntimePaths.current
        let presets=try Preset.bundled(in:URL(fileURLWithPath:CommandLine.arguments.last!))
        expect(presets.count==19 && Set(presets.map(\.id)).count==19,"catalog coverage")
        let importedFile=paths.directory.appendingPathComponent("external.json")
        var untrusted=Settings.starter(),cmd=Widget.make(.command)
        let canary=paths.directory.appendingPathComponent("preview-executed")
        cmd.executable="/usr/bin/touch";cmd.arguments=[canary.path];cmd.approved=true;cmd.lock=true
        var terminal=Widget.make(.terminal);terminal.approved=true;terminal.lock=true
        untrusted.widgets=[cmd,terminal]
        try atomicPrivateWrite(encodeConfig(untrusted),to:importedFile)
        let imported=try Settings.read(importedFile).sanitizedImport()
        expect(imported.widgets!.allSatisfy{!$0.approved && !$0.enabled && !$0.lock},"import default deny")
        let unmet=PresetDependencies.notes(untrusted,lookup:{_ in nil},installed:{_ in false},dockerPath:{nil})
        expect(unmet.joined().contains("brew install tmux") && unmet.joined().contains("missing"),"missing dependencies")
        let ops=presets.first{$0.id=="devops-command-center"}!.value
        expect(PresetDependencies.notes(ops,dockerPath:{nil}).joined().contains("Docker CLI missing"),"Docker status")
        let preflight=try Data(contentsOf:paths.applied)
        let surface=PresetSurface(frame:NSRect(x:0,y:0,width:540,height:320))
        let host=NSWindow(contentRect:surface.frame,styleMask:.borderless,backing:.buffered,defer:false)
        host.contentView=surface
        for config in presets.map(\.value)+[untrusted] {
            surface.value=config
            for lock in [false,true] {
                surface.lock=lock
                for size in [NSSize(width:360,height:225),NSSize(width:820,height:350),NSSize(width:320,height:520)] {
                    surface.setFrameSize(size)
                    let rep=surface.bitmapImageRepForCachingDisplay(in:surface.bounds)!
                    surface.cacheDisplay(in:surface.bounds,to:rep)
                    expect(rep.pixelsWide>=Int(size.width),"scaled bitmap rendered")
                }
            }
        }
        let names=try FileManager.default.contentsOfDirectory(atPath:paths.directory.path)
        expect(!names.contains(where:{$0.hasPrefix("tui-")}) && !names.contains("preview-executed") && tryData(paths.applied)==preflight,"preview has no activation or process side effects")
        model.startLayout();model.selection="starter-heading";model.update{$0.text="unsaved draft"}
        let beforeCopy=tryData(paths.applied)
        model.usePreset(presets[0].value,title:"test",applyNow:false)
        expect(tryData(paths.applied)==beforeCopy,"edit copy does not activate")
        let library=PresetLibrary()
        try library.save(model.draft,title:"Named / copy")
        let user=try library.contents()
        expect(user.contains{$0.title=="Named - copy"} && user.contains{$0.value.widgets?.first?.text=="unsaved draft"},"draft preserved and named preset round trip")
        for entry in presets.prefix(12) {
            let items=entry.value.widgets!
            expect(items.contains{$0.lock} && items.filter{$0.lock}.allSatisfy{$0.kind == .date && !$0.desktop && $0.lockFrame.y>=0.3 && $0.lockFrame.y+$0.lockFrame.height<0.75 && ($0.lockFrame.x>0.7 || $0.lockFrame.x+$0.lockFrame.width<0.3)},"independent side-only Lock layout")
            expect(items.allSatisfy{!$0.needsCommand || (!$0.enabled && !$0.approved)},"safe executable defaults")
            model.usePreset(entry.value,title:entry.title,applyNow:true)
            let target=try encodeConfig(entry.value)
            expect(tryData(paths.applied)==target && tryData(paths.config)==target && (try? encodeConfig(settings))==target,"live preset application \(entry.title)")
        }
        let prior=tryData(paths.directory.appendingPathComponent("previous-applied.json"))
        model.rollback();expect(tryData(paths.applied)==prior,"one-step wallpaper rollback")
        let classic=presets.first{$0.id=="classic"}!.value
        model.usePreset(classic,title:"Classic",applyNow:false)
        expect(model.draft.widgets==nil && model.widgets.map(\.id)==["classic-terminal","classic-panel","classic-clock"],"implicit legacy projection")
        let canvas=EditorSurface(frame:NSRect(x:0,y:0,width:900,height:600))
        canvas.model=model
        let canvasHost=NSWindow(contentRect:canvas.frame,styleMask:.borderless,backing:.buffered,defer:false)
        canvasHost.contentView=canvas
        let image=canvas.bitmapImageRepForCachingDisplay(in:canvas.bounds)!
        canvas.cacheDisplay(in:canvas.bounds,to:image)
        func pointer(_ type:NSEvent.EventType,_ x:CGFloat,_ y:CGFloat)->NSEvent {
            NSEvent.mouseEvent(with:type,location:canvas.convert(NSPoint(x:x,y:y),to:nil),modifierFlags:[],timestamp:0,windowNumber:canvasHost.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
        }
        let beforeDrag=model.widgets[0]
        canvas.mouseDown(with:pointer(.leftMouseDown,65,65))
        expect(model.selection=="classic-terminal","Classic terminal hit-test")
        canvas.mouseDragged(with:pointer(.leftMouseDragged,95,80))
        expect((model.selected?.frame.x ?? 0) > beforeDrag.frame.x && model.selected?.lockFrame==beforeDrag.lockFrame,"Classic mouse drag")
        let width=model.selected!.frame.width
        canvas.keyDown(with:NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.shift,timestamp:0,windowNumber:canvasHost.windowNumber,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:124)!)
        expect(model.selected!.frame.width>width,"Classic keyboard resize")
        print("PASS: native Classic hit testing, mouse drag, keyboard resize and Lock isolation")
        let terminalLayer=model.widgets[0]
        model.selection=terminalLayer.id
        model.update{$0.lockFrame.x=0.02;$0.lockFrame.width=0.7}
        expect(model.selected?.frame==terminalLayer.frame && model.selected?.lockFrame != terminalLayer.lockFrame,"independent Lock edit")
        model.update{$0.frame.width=0.3;$0.frame.x=0.2;$0.opacity=0.62;$0.fontSize=14;$0.refreshSeconds=2}
        expect(model.selected?.approved==true && model.selected?.frame.width==0.3,"style edit retains approval")
        model.duplicate();model.move(-1);model.remove()
        expect(model.widgets.count==3 && model.widgets.first?.id==terminalLayer.id,"classic layer duplication, reorder and removal")
        var legacy=classic
        legacy.terminal.provider="command";legacy.terminal.executable="/usr/bin/top";legacy.terminal.arguments=["-o","cpu"]
        legacy.desktop.panelProvider="command";legacy.desktop.panelExecutable="/bin/df";legacy.desktop.panelArguments=["-h"]
        legacy.lock.allowCustomTerminal=false
        model.usePreset(legacy,title:"Legacy",applyNow:false)
        let note=WidgetBuilder(item:nil,lock:true);note.choose("Text / Notes");model.accept(try note.candidate())
        try model.draft.validate()
        expect(model.widgets.first?.arguments==["-o","cpu"] && model.widgets.first?.lock==false && model.widgets[1].arguments==["-h"] && !model.widgets[1].lock,"legacy argv and opt-out preserved")
        expect(model.widgets.contains{$0.kind == .docker && $0.lock && !$0.desktop} && model.selected?.desktop==false,"independent Docker and Lock addition")
        let decoded=try JSONDecoder().decode(Settings.self,from:encodeConfig(model.draft))
        expect(decoded.widgets==model.widgets && decoded.terminal==legacy.terminal,"migration survives round trip")
        expect(decoded.sanitizedImport().widgets!.filter(\.needsCommand).allSatisfy{!$0.approved && !$0.enabled && !$0.lock},"imports require trust")
        for p in presets {var s=p.value;s.widgets=s.editableWidgets();try s.validate()}
        print("PASS: Classic projection, migration round trip, styling, independent geometry, legacy custom PTY and panel, lock privacy and Docker")
        let b=WidgetBuilder(item:nil,lock:false)
        for (title,kind,_) in WidgetBuilder.choices {
            b.choose(title);expect(b.item.kind==kind && !b.running && !b.item.approved,"passive widget selection")
            if !b.item.needsCommand {_=try b.candidate()}
        }
        for t in CommandTemplate.all {b.use(t);expect(b.line==t.line && !b.running && !b.item.approved && !t.help.isEmpty,"passive template")}
        let literals=["/bin/echo","a b","a'b","","$HOME",";","back\\slash"]
        let tokens=try CommandLineParser.tokens(CommandLineParser.join(literals))
        expect(tokens==literals,"quote round trip")
        for bad in ["echo a | cat","echo $HOME","echo 'unfinished","a; b","bash -c 'pwd'"] {expect((try? CommandLineParser.resolve(bad))==nil,"implicit shell denied")}
        b.choose("Custom Command");b.line="/bin/pwd";b.item.workingDirectory=paths.directory.path
        var trial=try b.candidate()
        func runTrial(_ w:Widget,_ token:TrialToken=TrialToken())->CommandResult {CommandTrial.run(w,resources:paths.directory,token:token)}
        expect(!runTrial(trial).succeeded,"unapproved test blocked")
        trial.approved=true
        let cwdResult=runTrial(trial)
        expect(cwdResult.succeeded && cwdResult.text.contains(paths.directory.lastPathComponent),"real working directory")
        let edit=WidgetBuilder(item:trial,lock:false);edit.item.workingDirectory="/"
        let changed=try edit.candidate();expect(!changed.approved && changed.providerKey != trial.providerKey,"directory revokes approval")
        let file=paths.directory.appendingPathComponent("script with spaces.sh")
        try "printf '%s' \"$1\"".write(to:file,atomically:true,encoding:.utf8)
        b.use(CommandTemplate.all.first{$0.title=="Custom Shell Script"}!)
        b.line=CommandLineParser.join(["/bin/bash",file.path,"literal $HOME"])
        var script=try b.candidate()
        expect(!script.approved,"script requires review")
        script.approved=true
        expect(runTrial(script).text=="literal $HOME","trusted script and quoted literal")
        print("PASS: Custom Script template, path with spaces and literal arguments")
        trial.executable="/usr/bin/printf";trial.arguments=["\\033[31mred\\033[0m"]
        let ansi=runTrial(trial)
        expect(ansi.exitCode==0 && parseANSI(ansi.text).first?.first?.text=="red","ANSI output")
        trial.executable="/bin/bash";trial.arguments=["-c","exit 17"]
        expect(runTrial(trial).exitCode==17,"exit code")
        trial.executable="/bin/sleep";trial.arguments=["6"];trial.timeoutSeconds=0.1
        expect(runTrial(trial).state.contains("timed out"),"timeout")
        trial.timeoutSeconds=6
        let cancel=TrialToken();DispatchQueue.global().asyncAfter(deadline:.now()+0.1){cancel.cancel()}
        expect(runTrial(trial,cancel).state=="Cancelled","cancellation")
        b.start(trial);b.cancel()
        expect(WidgetBuilder.trials.wait(timeout:.now()+1) == .success,"cancel pending UI test")
        _=SystemReadings.sample(.cpu);Thread.sleep(forTimeInterval:0.1)
        for kind in [WidgetKind.cpu,.memory,.disk,.battery] {
            let result=SystemReadings.sample(kind)
            expect(result.succeeded ? !result.text.isEmpty:kind == .battery && !result.state.isEmpty,"native system metrics")
        }
        print("PASS: 14 choices, nine templates, literal argv, real cwd, refusal, ANSI, exit 17, timeout, cancellation, CPU, memory, disk and battery")
        print("PASS: all 19 presets plus approved canary rendered on two surfaces at three sizes, preview isolation, missing dependencies, private recovery copies, sanitized import, 12 hot applies and rollback")
        print("PASS: native model add/duplicate/reorder/remove, inspector, command approval/revocation, save/apply, drawable widget preview, diagnostics redaction")
    }
}
