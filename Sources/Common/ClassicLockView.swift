import AppKit
import Darwin
final class MonitorView: NSView {
    var regions=[ClassicRole:NSRect]()
    var classicPart:ClassicRole?
    var frameData: Frame?, boxes: [Box] = [], dockerState = "connecting", fresh = false
    var dockerUpdated: Date? = nil
    var fallback: String = "Waiting for btop..."
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        ansiPaletteOverride=settings.theme.ansiPalette?.compactMap(RGB.hex)
        defer{ansiPaletteOverride=nil}
        let bg = nsColor(background); if classicPart==nil {bg.setFill(); NSBezierPath(rect:bounds).fill()}
        let W = bounds.width, H = bounds.height
        guard W > 0, H > 0 else { return }
        // Center the terminal in the safe area between system clock and account.
        let safeTop = H * CGFloat(settings.lock.top), safeBottom = H * CGFloat(settings.lock.bottom)
        let leftWidth = W * CGFloat(settings.lock.width/settings.lock.stretch)
        let dockerRows = settings.lock.dockerRows, terminalRows = settings.lockTerminalVisible ? rows : 0
        let totalRows = terminalRows + (settings.lock.showDocker ? dockerRows + 2 : 0) + 3
        let baseFont = NSFont(name:settings.theme.font,size:12) ?? NSFont.monospacedSystemFont(ofSize:12,weight:.regular)
        let unit = ("M" as NSString).size(withAttributes:[.font:baseFont]).width / 12
        var fontSize = min(CGFloat(settings.lock.maxFont), leftWidth / (CGFloat(cols)*unit), max(1,H-safeTop-safeBottom) / (CGFloat(totalRows)*1.20))
        while fontSize >= 4 {
            let f = NSFont(name:settings.theme.font,size:fontSize) ?? NSFont.monospacedSystemFont(ofSize:fontSize,weight:.regular)
            let line = max(ceil(f.ascender-f.descender+f.leading),fontSize*1.26)
            if line*CGFloat(totalRows) <= H-safeTop-safeBottom {break};fontSize -= 0.25
        }
        guard fontSize >= 4 else { return }
        let font = NSFont(name:settings.theme.font,size:fontSize) ?? NSFont.monospacedSystemFont(ofSize:fontSize,weight:.regular)
        let bold = NSFont(name:settings.theme.boldFont,size:fontSize) ?? font
        let cell = ("M" as NSString).size(withAttributes:[.font:font]).width
        let step = max(ceil(font.ascender-font.descender+font.leading),fontSize*1.26)
        let x = (W-CGFloat(cols)*cell)/2
        let top = safeTop + max(0,(H-safeTop-safeBottom-CGFloat(totalRows)*step)/2)
        NSGraphicsContext.saveGraphicsState()
        let regionWidth=CGFloat(cols)*cell*settings.lock.stretch,regionX=(W-regionWidth)/2
        let hasPanel=settings.lock.showDocker
        let cut=top+CGFloat(terminalRows+2)*step
        let body=NSRect(x:regionX,y:top,width:regionWidth,height:cut-top+(hasPanel ? 0:step))
        regions[.terminal]=body;regions[.heading]=body
        regions[.panel]=NSRect(x:regionX,y:cut,width:regionWidth,height:CGFloat(dockerRows+3)*step)
        let stretch = NSAffineTransform()
        stretch.translateX(by: W / 2, yBy: 0)
        stretch.scaleX(by: CGFloat(settings.lock.stretch), yBy: 1)
        stretch.translateX(by: -W / 2, yBy: 0)
        stretch.concat()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let green = RGB.hex(settings.theme.accent)!, subdued = RGB.hex(settings.theme.muted)!, white = RGB.hex(settings.theme.foreground)!
        // Strict clip protects top and bottom reserved bands.
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect:NSRect(x:x,y:top,width:CGFloat(cols)*cell,height:max(0,H-top-safeBottom))).addClip()
        func drawLine(_ spans:[[Span]].Element, _ row:Int) {
            if let part=classicPart {
                let inPanel=settings.lock.showDocker && row>=terminalRows+2
                if (part == .panel) != inPanel {return}
            }
            var column = 0
            for span in spans {
                guard column < cols else { break }
                let text = String(span.text.prefix(cols-column))
                let length = text.count
                guard length > 0 else { continue }
                let s=span.style
                let fg=nsColor(s.reverse ? s.bg:s.fg)
                let rawBG = s.reverse ? s.fg:s.bg
                let spanBG = rawBG == RGB(0,0,0) ? bg : nsColor(rawBG)
                let rect=NSRect(x:x+CGFloat(column)*cell,y:top+CGFloat(row)*step,width:CGFloat(length)*cell,height:step)
                if rawBG != RGB(0,0,0) { spanBG.setFill(); NSBezierPath(rect:rect).fill() }
                NSGraphicsContext.saveGraphicsState(); NSBezierPath(rect:rect).addClip()
                (text as NSString).draw(at:rect.origin,withAttributes:[.font:s.bold ? bold:font,.foregroundColor:s.dim ? fg.blended(withFraction:0.32,of:bg) ?? fg:fg])
                NSGraphicsContext.restoreGraphicsState(); column += length
            }
        }
        func plain(_ text:String, _ color:RGB, _ row:Int) { var s=Style(); s.fg=color; drawLine([Span(text:text,style:s)],row) }
        if settings.lock.showTitle { plain(settings.lock.title,green,0) }
        if settings.lockTerminalVisible {
        if let data = frameData {
            for (i,line) in data.lines.enumerated() { drawLine(line,i+2) }
        } else {
            // First launch has no invented samples: show a ready layout immediately.
            plain(border(settings.terminal.isCustom ? settings.terminal.displayName : "cpu / mem / proc"),green,2)
            for i in 0..<rows-2 {
                let content = i == 2 ? "\(settings.terminal.displayName) unavailable or starting" : i == 4 ? fallback : ""
                plain("│"+fit(content,cols-2)+"│",subdued,i+3)
            }
            plain("└"+String(repeating:"─",count:cols-2)+"┘",green,rows+1)
        }
        }
        let footer = terminalRows+2
        var page = 0, pages = 1
        if settings.lock.showDocker {
        let state = dockerUpdated == nil ? "waiting for collector" : dockerState
        plain(border("docker / \(state)"),green,footer)
        let perPage=dockerRows*2; pages=max(1,(boxes.count+perPage-1)/perPage)
        page=Int(Date().timeIntervalSince1970/settings.lock.pageSeconds)%pages
        let items=Array(boxes.dropFirst(page*perPage).prefix(perPage))
        let leftSlot=(cols-3)/2, rightSlot=cols-3-leftSlot
        for r in 0..<dockerRows {
            func slot(_ i:Int, _ width:Int)->String {
                guard i<items.count else {
                    return fit(i==0 && boxes.isEmpty ? (dockerUpdated == nil ? " waiting for collector..." : (dockerState.contains("unavailable") || dockerState.contains("not found") || dockerState.contains("No local") ? " Docker data unavailable" : " no active containers")) : "",width)
                }
                let b=items[i]
                return " " + fit(b.name,width-18) + " " + fit(b.context,12) + " UP "
            }
            plain("│"+slot(r,leftSlot)+"│"+slot(r+dockerRows,rightSlot)+"│",green,footer+1+r)
        }
        plain("└"+String(repeating:"─",count:cols-2)+"┘",green,footer+dockerRows+1)
        }
        let status: String
        if !settings.lockTerminalVisible { status="TERMINAL OFF" } else if let data=frameData {
            status=fresh && Date().timeIntervalSince(data.date)<max(4,settings.terminal.refreshSeconds*3) ? "LIVE" : "STALE · waiting for live"
        } else { status="NATIVE METRICS / terminal pending" }
        plain("\(status)   ·   \(page+1)/\(pages)   ·   \(settings.terminal.displayName) \(settings.terminal.refreshSeconds)s / docker \(settings.lock.dockerSeconds)s",fresh ? subdued:white,footer+(settings.lock.showDocker ? dockerRows+2 : 0))
        NSGraphicsContext.restoreGraphicsState()
    }
}


final class NativeMetrics {
    private var previous:[UInt32]?
    func sample()->String {
        let host=mach_host_self();defer{mach_port_deallocate(mach_task_self_,host)}
        var cpu=host_cpu_load_info();var count=mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size/MemoryLayout<integer_t>.size);let cap=Int(count)
        let rc=withUnsafeMutablePointer(to:&cpu){p in p.withMemoryRebound(to:integer_t.self,capacity:cap){host_statistics(host,HOST_CPU_LOAD_INFO,$0,&count)}}
        var cpuText="--"
        if rc == KERN_SUCCESS {
            let values=[cpu.cpu_ticks.0,cpu.cpu_ticks.1,cpu.cpu_ticks.2,cpu.cpu_ticks.3]
            if let old=previous {let d=zip(values,old).map{Double($0.0 &- $0.1)};let sum=d.reduce(0,+);if sum>0 {cpuText=String(format:"%.1f%%",100*(d[0]+d[1]+d[3])/sum)}}
            previous=values
        }
        var vm=vm_statistics64();var n=mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size/MemoryLayout<integer_t>.size);let cap2=Int(n)
        let rv=withUnsafeMutablePointer(to:&vm){p in p.withMemoryRebound(to:integer_t.self,capacity:cap2){host_statistics64(host,HOST_VM_INFO64,$0,&n)}}
        var ramText="--"
        if rv == KERN_SUCCESS {let pages=max(0,Double(vm.internal_page_count)-Double(vm.purgeable_count))+Double(vm.wire_count)+Double(vm.compressor_page_count);ramText=String(format:"%.1f / %.1f GiB",pages*Double(vm_kernel_page_size)/1073741824,Double(ProcessInfo.processInfo.physicalMemory)/1073741824)}
        return "CPU \(cpuText)    RAM \(ramText)"
    }
}


// Preserve the original cell layout, margins, pagination, safe areas and three-line
// clock. Only a user edit introduces a transform relative to this display's geometry.
func paintClassic(_ view:WidgetWallpaperView,_ w:Widget,_ sample:WidgetSample?,desktop:((ClassicRole,Frame?,WidgetSample?)->Void)?) {
    guard let role=w.classicRole else{return}
    let saved=settings
    let savedPalette=ansiPaletteOverride
    defer {ansiPaletteOverride=savedPalette}
    settings=view.configuration
    defer {settings=saved}
    var source=settings;source.widgets=nil
    guard let original=source.editableWidgets().first(where:{$0.classicRole==role}) else{return}
    let lock=view.lockSurface,from=lock ? original.lockFrame:original.frame,to=(lock ? w.lockFrame:w.frame).clamped()
    let size=view.bounds.size
    NSGraphicsContext.saveGraphicsState()
    defer{NSGraphicsContext.restoreGraphicsState()}
    let context=NSGraphicsContext.current!.cgContext
    let destination=NSRect(x:to.x*size.width,y:to.y*size.height,width:to.width*size.width,height:to.height*size.height)
    view.resolved[w.id]=destination
    view.originFrames[w.id]=from
    context.setAlpha(min(1,max(0,w.opacity)))
    if w.background != source.theme.background {
        widgetColor(w.background).setFill();destination.fill()
    }
    if w.borderWidth>0 {
        widgetColor(w.borderColor).setStroke()
        let path=NSBezierPath(roundedRect:destination,xRadius:w.cornerRadius,yRadius:w.cornerRadius)
        path.lineWidth=w.borderWidth;path.stroke()
    }
    if from != to || w.padding != 0 {
        let pad=min(max(0,w.padding),min(destination.width,destination.height)*0.45)
        context.translateBy(x:destination.minX+pad,y:destination.minY+pad)
        context.scaleBy(x:(destination.width-pad*2)/(size.width*from.width),y:(destination.height-pad*2)/(size.height*from.height))
        context.translateBy(x:-from.x*size.width,y:-from.y*size.height)
    }
    settings.theme.background=w.background;settings.theme.foreground=w.foreground
    if w.foreground != source.theme.foreground {settings.theme.accent=w.foreground;settings.theme.muted=w.foreground}
    if role == .clock {
        settings.desktop.clockSize=w.fontSize;settings.desktop.timeFormat=w.format
    } else {
        settings.theme.font=w.font
        if w.font != original.font {settings.theme.boldFont=w.font}
        if w.fontSize != original.fontSize {settings.desktop.maxFont=w.fontSize;settings.lock.maxFont=w.fontSize}
    }
    if role == .terminal {
        settings.desktop.showBtop=true;settings.lock.showBtop=true;settings.lock.allowCustomTerminal=true
        settings.terminal.columns=w.columns;settings.terminal.rows=w.rows;settings.terminal.refreshSeconds=w.refreshSeconds
        if w.executable != original.executable || w.arguments != original.arguments {settings.terminal.provider="command";settings.terminal.label=w.name}
    } else if role == .panel {
        settings.desktop.showDocker=true;settings.lock.showDocker=true
        settings.desktop.dockerSeconds=w.refreshSeconds
    } else if role == .heading {
        if w.text != original.text {settings.lock.title=w.text;settings.desktop.title=w.text;settings.desktop.showHost=false}
    } else {settings.desktop.showClock=true}
    let allowed = !w.needsCommand || w.approved
    let available=allowed ? sample:nil
    var data:Frame?=available.flatMap{$0.text.isEmpty || w.kind == .docker ? nil:Frame(lines:Array(parseANSI($0.text).prefix(w.rows)),date:$0.date)}
    // The footer reports terminal freshness, independently of the Docker poll.
    if role == .panel,let terminal=view.configuration.widgets?.first(where:{$0.classicRole == .terminal && $0.enabled && $0.approved && (lock ? $0.lock:$0.desktop)}),
       let frame=view.snapshot?.samples[terminal.id],frame.providerKey==terminal.providerKey,!frame.text.isEmpty {
        settings.terminal.refreshSeconds=terminal.refreshSeconds
        data=Frame(lines:[],date:frame.date)
    }
    if lock {
        let monitor=MonitorView(frame:view.bounds)
        monitor.classicPart=role;monitor.frameData=data
        monitor.fresh=data.map{SnapshotFreshness.isFresh($0.date,interval:settings.terminal.refreshSeconds)} ?? false
        monitor.fallback=allowed ? available?.state ?? "Waiting for collector":"Review and approve this command"
        monitor.boxes=available?.containers ?? [];monitor.dockerUpdated=available?.date;monitor.dockerState=available?.state ?? "Waiting for collector"
        if view.previewOnly {monitor.fallback="Preview · providers off"}
        monitor.draw(view.bounds)
        view.recordRegion(w,monitor.regions[role])
    } else {desktop?(role,data,available)}
}
