import AppKit
import SwiftUI
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

// Captures the real product views in an isolated runtime. No rendered mockups, process names or private output.
@main struct ReleaseMedia {
    static func main() throws {
        let args=CommandLine.arguments;guard let i=args.firstIndex(of:"--output"),args.indices.contains(i+1) else{fatalError("--output required")}
        let output=URL(fileURLWithPath:args[i+1],isDirectory:true);try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let app=NSApplication.shared;app.setActivationPolicy(.regular)
        if let url=Bundle.main.url(forResource:"TerminalWall",withExtension:"icns"),let icon=NSImage(contentsOf:url) {app.applicationIconImage=icon}
        try privateDirectory(RuntimePaths.current.directory,create:true)
        let store=ConfigurationStore(paths:RuntimePaths.current);settings=Settings.starter();try store.save(settings);try store.apply(settings)
        let delegate=Delegate(),model=ManagementModel(delegate:Delegate())
        model.delegate=delegate;delegate.model=model;model.draft=settings
        let window=makeManagementWindow(model:model);delegate.manager=window;window.setContentSize(NSSize(width:1240,height:800));window.orderFront(nil)
        delegate.ensureCollector()
        defer{delegate.child?.terminate();window.orderOut(nil)}
        func settle(_ seconds:Double=0.35){delegate.tick();model.pulse+=1;RunLoop.main.run(until:Date().addingTimeInterval(seconds));window.contentView?.layoutSubtreeIfNeeded();window.contentView?.displayIfNeeded()}
        func capture()->CGImage {
            settle()
            var captured:CGImage?,failure:Error?,complete=false
            Task { @MainActor in
                do {
                    let content=try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
                    guard let own=content.windows.first(where:{$0.windowID==CGWindowID(window.windowNumber)}) else{throw ConfigError("Capture window not found")}
                    let filter=SCContentFilter(desktopIndependentWindow:own),config=SCStreamConfiguration()
                    config.width=Int(own.frame.width*2);config.height=Int(own.frame.height*2);config.showsCursor=false;config.ignoreShadowsSingleWindow=true
                    captured=try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
                } catch {failure=error}
                complete=true
            }
            while !complete {RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
            guard let original=captured else{fatalError("Actual window capture unavailable: \(String(describing:failure)). Do not substitute fabricated screenshots.")}
            let width=1240,height=Int(CGFloat(original.height)*CGFloat(width)/CGFloat(original.width))
            let context=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.interpolationQuality = .high;context.draw(original,in:CGRect(x:0,y:0,width:width,height:height));return context.makeImage()!
        }
        func png(_ name:String){let image=capture();let dest=CGImageDestinationCreateWithURL(output.appendingPathComponent(name+".png") as CFURL,UTType.png.identifier as CFString,1,nil)!;CGImageDestinationAddImage(dest,image,nil);precondition(CGImageDestinationFinalize(dest))}
        app.appearance=NSAppearance(named:.darkAqua);model.section="Welcome";settle(1);png("welcome-dark")
        model.section="Editor";model.selection="starter-heading";settle(1);png("editor-dark")
        app.appearance=NSAppearance(named:.aqua);settle();png("editor-light")
        app.appearance=NSAppearance(named:.darkAqua);model.lockSurface=true;model.update{$0.lock=true};settle();png("lock-layout")
        model.lockSurface=false;model.section="Appearance";settle();png("appearance")
        model.section="Editor";model.selection="starter-heading"
        let count=20,dest=CGImageDestinationCreateWithURL(output.appendingPathComponent("editor-demo.gif") as CFURL,UTType.gif.identifier as CFString,count,nil)!
        CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        for index in 0..<count {
            if index>=4 && index<11 {model.update{$0.frame.x=0.06+Double(index-3)*0.012}}
            if index==11 {model.update{$0.cornerRadius=24;$0.borderWidth=2;$0.foreground="#82E7C1"}}
            if index==14 {model.lockSurface=true;model.update{$0.lock=true}}
            if index==17 {model.lockSurface=false}
            let image=capture();CGImageDestinationAddImage(dest,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.35]] as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(dest))
        print("Captured real native product views: welcome, dark/light editor, Lock layout, appearance and 20-frame editing GIF.")
    }
}
