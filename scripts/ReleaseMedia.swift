import AppKit
import SwiftUI
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

// Captures the real product views in an isolated runtime. No rendered mockups, process names or private output.
@main struct ReleaseMedia {
    static func main() {
        do {try run()} catch {fputs("Capture failed: \(error)\n",stderr);exit(1)}
    }
    static func run() throws {
        let args=CommandLine.arguments;guard let i=args.firstIndex(of:"--output"),args.indices.contains(i+1) else{fatalError("--output required")}
        let output=URL(fileURLWithPath:args[i+1],isDirectory:true);try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let app=NSApplication.shared;app.setActivationPolicy(.accessory);app.finishLaunching();app.activate()
        if let url=Bundle.main.url(forResource:"TerminalWall",withExtension:"icns"),let icon=NSImage(contentsOf:url) {app.applicationIconImage=icon}
        try privateDirectory(RuntimePaths.current.directory,create:true)
        let store=ConfigurationStore(paths:RuntimePaths.current);settings=Settings.starter();try store.save(settings);try store.apply(settings)
        let delegate=Delegate(),model=ManagementModel(delegate:delegate)
        model.delegate=delegate;delegate.model=model;model.draft=settings;delegate.installStatusItem();delegate.installMainMenu()
        let window=makeManagementWindow(model:model);delegate.manager=window;window.setContentSize(NSSize(width:1240,height:800));window.makeKeyAndOrderFront(nil)
        delegate.ensureCollector()
        defer{delegate.child?.terminate();window.orderOut(nil)}
        func settle(_ seconds:Double=0.35){delegate.tick();model.pulse+=1;RunLoop.main.run(until:Date().addingTimeInterval(seconds));window.contentView?.layoutSubtreeIfNeeded();window.contentView?.displayIfNeeded()}
        func capture(_ target:NSWindow?=nil)throws->CGImage {
            settle()
            var captured:CGImage?,failure:Error?,complete=false
            Task { @MainActor in
                do {
                    let content=try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:false)
                    guard let own=content.windows.first(where:{$0.windowID==CGWindowID((target ?? window).windowNumber)}) else{throw ConfigError("Capture window not found")}
                    let filter=SCContentFilter(desktopIndependentWindow:own),config=SCStreamConfiguration()
                    config.width=Int(own.frame.width);config.height=Int(own.frame.height);config.showsCursor=false;config.ignoreShadowsSingleWindow=true
                    captured=try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
                } catch {failure=error}
                complete=true
            }
            while !complete {RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
            guard let original=captured else{throw failure ?? ConfigError("Window capture failed")}
            let width=target == nil ? 1240:1440,height=Int(CGFloat(original.height)*CGFloat(width)/CGFloat(original.width))
            let context=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.interpolationQuality = .high;context.draw(original,in:CGRect(x:0,y:0,width:width,height:height));return context.makeImage()!
        }
        func png(_ name:String,_ target:NSWindow?=nil)throws{let image=try capture(target);let dest=CGImageDestinationCreateWithURL(output.appendingPathComponent(name+".png") as CFURL,UTType.png.identifier as CFString,1,nil)!;CGImageDestinationAddImage(dest,image,nil);precondition(CGImageDestinationFinalize(dest))}
        app.appearance=NSAppearance(named:.darkAqua)
        let presets=try Preset.bundled(in:Bundle.main.resourceURL!.appendingPathComponent("Runtime/presets"))
        if ProcessInfo.processInfo.environment["TW_EDITOR_MEDIA"]=="1" {
            model.draft=presets.first{$0.id=="classic"}!.value
            model.draft.desktop.showHost=false
            model.section="Editor";model.selection="classic-terminal"
            settle(1);try png("classic-editor")
            model.editWidget()
            guard let builder=model.builder else{throw ConfigError("Could not open builder")}
            builder.choose("Analog Clock");settle(1)
            guard window.attachedSheet != nil else{throw ConfigError("Missing widget sheet")}
            try png("add-widget")
            builder.choose("Custom Command");builder.line="/bin/date '+%A, %d %B %Y  %T'";builder.item.name="Local date and time"
            var date=try builder.candidate();date.approved=true;builder.start(date)
            settle(1);guard builder.currentResult?.exitCode==0 else{throw ConfigError("Date test failed")}
            try png("custom-command")
            print("Captured real Classic editor and two widget sheets.")
            return
        }
        if let status=delegate.status,let button=status.button,let menu=status.menu {
            let pid=ProcessInfo.processInfo.processIdentifier
            // Menu tracking runs a nested loop. Capture only this process's real popup, never the display.
            _=menu.size
            let timer=Timer(timeInterval:0.65,repeats:false){_ in
                SCShareableContent.getExcludingDesktopWindows(false,onScreenWindowsOnly:true){content,error in
                    let own=content?.windows.filter{$0.owningApplication?.processID==pid} ?? []
                    guard let popup=own.first(where:{$0.windowLayer>0 && $0.frame.width>145 && $0.frame.width<600 && $0.frame.height>170}) else{DispatchQueue.main.async{menu.cancelTracking()};return}
                    let filter=SCContentFilter(desktopIndependentWindow:popup),config=SCStreamConfiguration()
                    config.width=Int(popup.frame.width);config.height=Int(popup.frame.height);config.showsCursor=false;config.ignoreShadowsSingleWindow=true
                    SCScreenshotManager.captureImage(contentFilter:filter,configuration:config){image,_ in
                        if let image,let dst=CGImageDestinationCreateWithURL(output.appendingPathComponent("menu-bar.png") as CFURL,UTType.png.identifier as CFString,1,nil){CGImageDestinationAddImage(dst,image,nil);_ = CGImageDestinationFinalize(dst)}
                        DispatchQueue.main.async{menu.cancelTracking()}
                    }
                }
            }
            RunLoop.main.add(timer,forMode:.common)
            let timeout=Timer(timeInterval:5,repeats:false){_ in menu.cancelTracking()}
            RunLoop.main.add(timeout,forMode:.common)
            button.performClick(nil)
            settle(0.9);timer.invalidate();timeout.invalidate()
        }
        if !FileManager.default.fileExists(atPath:output.appendingPathComponent("menu-bar.png").path) {
            fputs("Status popup unavailable. Retry in an active graphical session.\n",stderr)
        }
        model.section="Presets";settle(1);try png("gallery")
        let canvas=NSRect(x:0,y:0,width:1440,height:900)
        let proof=NSWindow(contentRect:canvas,styleMask:.borderless,backing:.buffered,defer:false)
        proof.isReleasedWhenClosed=false;proof.hasShadow=false;proof.ignoresMouseEvents=true
        let surface=PresetSurface(frame:canvas);proof.contentView=surface
        proof.orderBack(nil)
        for entry in presets.prefix(12) {
            surface.value=entry.value;surface.needsDisplay=true;try png(entry.id,proof)
        }
        surface.lock=true;surface.value=presets[1].value;surface.needsDisplay=true;try png("nord-lock",proof)
        proof.orderOut(nil);window.orderFront(nil)
        model.draft=presets[1].value;model.section="Editor";model.selection=model.widgets.first?.id;settle();try png("editor-rc2")
        model.draft=settings;model.selection=nil
        app.appearance=NSAppearance(named:.darkAqua);model.section="Welcome";settle(1);try png("welcome-dark")
        model.section="Editor";model.selection="starter-heading";settle(1);try png("editor-dark")
        app.appearance=NSAppearance(named:.aqua);settle();try png("editor-light")
        app.appearance=NSAppearance(named:.darkAqua);model.lockSurface=true;model.update{$0.lock=true};settle();try png("lock-layout")
        model.lockSurface=false;model.section="Appearance";settle();try png("appearance")
        model.section="Editor";model.selection="starter-heading"
        let count=20,dest=CGImageDestinationCreateWithURL(output.appendingPathComponent("editor-demo.gif") as CFURL,UTType.gif.identifier as CFString,count,nil)!
        CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        for index in 0..<count {
            if index>=4 && index<11 {model.update{$0.frame.x=0.06+Double(index-3)*0.012}}
            if index==11 {model.update{$0.cornerRadius=24;$0.borderWidth=2;$0.foreground="#82E7C1"}}
            if index==14 {model.lockSurface=true;model.update{$0.lock=true}}
            if index==17 {model.lockSurface=false}
            let image=try capture();CGImageDestinationAddImage(dest,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.35]] as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(dest))
        print("Captured gallery, twelve presets, Lock preview, Welcome, editor, appearance and 20-frame editing GIF.")
    }
}
