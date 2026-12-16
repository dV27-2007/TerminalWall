import AppKit
import Foundation

// Run the product delegate with actual AppKit and a collector from the tested bundle.
@main struct MenuLifecycle {
    static func check(_ condition:Bool,_ reason:String) {
        guard condition else{fputs("FAIL: \(reason)\n",stderr);NSApp.terminate(nil);return}
    }
    static func main(){
        let app=NSApplication.shared
        let d=Delegate()
        var terminal=Widget.make(.terminal);terminal.approved=true;terminal.timeoutSeconds=6
        let result=CommandTrial.run(terminal,resources:Bundle.main.resourceURL!.appendingPathComponent("Runtime"),token:TrialToken())
        guard result.succeeded,!result.text.isEmpty else{fatalError("PTY trial failed: "+result.state)}
        print("PASS: Test Command captured a real btop frame through a disposable tmux PTY")
        app.delegate=d
        let runtime=RuntimePaths.current.directory
        DispatchQueue.main.asyncAfter(deadline:.now()+1.5) {
            check(app.activationPolicy() == .accessory,"agent activation policy")
            check(d.manager==nil && d.windows.count==NSScreen.screens.count && !d.windows.isEmpty,"background launch and screen count")
            check(d.status?.button?.image?.isTemplate==true,"template status icon")
            guard let menu=d.status?.menu,let collector=d.child,collector.isRunning else {check(false,"missing menu or collector");return}
            let pid=collector.processIdentifier
            try! String(pid).write(to:runtime.appendingPathComponent("test-pid"),atomically:true,encoding:.utf8)
            let items=menu.items.filter{!$0.isSeparatorItem}
            check(items.count==9 && items.allSatisfy{$0.action != nil && $0.target === d},"native menu routing")
            func choose(_ index:Int){menu.performActionForItem(at:menu.index(of:items[index]))}
            let original=d.windows.map(\.windowNumber)
            choose(0)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.7){
                check(d.manager?.isVisible==true && d.manager?.canBecomeKey==true && app.activationPolicy() == .accessory,"open accessory editor")
                check(d.manager?.isKeyWindow==true && app.isActive,"editor must receive keyboard focus")
                print("Editor key=\(d.manager?.isKeyWindow == true), active=\(app.isActive)")
                d.model.draft.desktop.title="pending edit"
                let close=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,timestamp:0,windowNumber:d.manager!.windowNumber,context:nil,characters:"w",charactersIgnoringModifiers:"w",isARepeat:false,keyCode:13)!
                check(app.mainMenu?.performKeyEquivalent(with:close)==true,"Command-W")
                check(d.manager==nil && d.windows.map(\.windowNumber)==original && d.windows.allSatisfy{$0.isVisible},"closing editor keeps desktop")
                check(!d.applicationShouldTerminateAfterLastWindowClosed(app),"close does not quit")
                choose(0)
                check(d.manager?.isVisible==true && d.model.draft.desktop.title=="pending edit","reopen preserves draft")
                choose(1);check(d.model.section=="Presets","gallery")
                choose(2);check(d.paused && d.windows.allSatisfy{!$0.isVisible} && FileManager.default.fileExists(atPath:d.disabledMarker.path),"disable desktop")
                choose(2);check(!d.paused && d.windows.allSatisfy{$0.isVisible},"enable desktop")
                choose(3);check(d.model.draft.desktop.title=="pending edit","reload preserves edits")
                choose(4);check(d.model.section=="General","settings")
                choose(5);check(d.model.section=="Diagnostics","diagnostics")
                d.manager?.close()
                d.sleep();check(d.suspended,"sleep callback")
                d.wake();check(!d.suspended,"wake callback")
                d.lockEvent(Notification(name:.init("test-lock")));check(d.suspended && d.windows.allSatisfy{!$0.isVisible},"lock callback")
                d.unlockEvent(Notification(name:.init("test-unlock")));check(!d.suspended,"unlock callback")
                d.inactive();check(d.suspended,"session inactive")
                d.activated();d.rebuild()
                check(d.windows.count==NSScreen.screens.count && d.windows.allSatisfy{$0.ignoresMouseEvents && !$0.canBecomeKey},"display rebuild")
                DispatchQueue.main.asyncAfter(deadline:.now()+2.3){
                    check(d.child?.processIdentifier==pid && collector.isRunning,"collector stayed alive")
                    check(d.widgetSnapshot?.samples["starter-metrics"] != nil,"real wallpaper metrics after closing")
                    check(app.activationPolicy() == .accessory,"no Dock policy transition")
                    print("PASS: background launch, menu, close/reopen, draft, wallpaper, reload, session callbacks, display rebuild, same live collector")
                    let model=d.model!
                    let classic=try! Settings.read(Bundle.main.resourceURL!.appendingPathComponent("Runtime/presets/classic.json"))
                    model.usePreset(classic,title:"Classic",applyNow:false)
                    model.selection="classic-terminal"
                    model.update{$0.name="Edited Classic"}
                    model.save();model.apply()
                    check(settings.widgets?.first?.name=="Edited Classic","materialized Classic hot apply")
                    let saved=try! Settings.read(RuntimePaths.current.config)
                    check(saved.widgets==settings.widgets && saved.terminal==classic.terminal,"Classic persisted")
                    let first=Date()
                    var observed=Set<Date>(),frames=Set<String>()
                    func verifyStream(){
                        let now=Date()
                        if let s=d.widgetSnapshot?.samples["classic-terminal"],s.date>first,!s.text.isEmpty {
                            observed.insert(s.date);frames.insert(s.text)
                        }
                        if observed.count>=2 && frames.count>=2 && d.widgetSnapshot?.samples["classic-panel"] != nil {
                            check(d.child?.processIdentifier==pid,"collector restarted on Classic edit")
                            model.rollback()
                            check(settings.widgets?.first?.id=="starter-heading","restored previous preset")
                            print("PASS: saved Classic edit, hot apply, changing real terminal output, Docker snapshot and rollback on one collector")
                            choose(8)
                        } else if now.timeIntervalSince(first)>15 {
                            check(false,"Classic samples stopped changing")
                        } else {DispatchQueue.main.asyncAfter(deadline:.now()+0.4){verifyStream()}}
                    }
                    verifyStream()
                }
            }
        }
        withExtendedLifetime(d){app.run()}
    }
}
