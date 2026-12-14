import Foundation
import AppKit

@main struct ManagementTests {
    static func expect(_ value:Bool,_ name:String){if !value {fatalError(name)}}
    static func tryData(_ url:URL)->Data? {try? Data(contentsOf:url)}
    static func main() throws {
        _=NSApplication.shared
        try privateDirectory(RuntimePaths.current.directory,create:true)
        let delegate=Delegate();let model=ManagementModel(delegate:delegate);delegate.model=model
        model.draft=Settings();model.draft.desktop.showBtop=true;model.convert()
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
        print("PASS: native model add/duplicate/reorder/remove, inspector, command approval/revocation, save/apply, drawable widget preview, diagnostics redaction")
    }
}
