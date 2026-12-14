import AppKit
import Darwin
final class MonitorView: NSView {
    var frameData: Frame?, boxes: [Box] = [], dockerState = "connecting", fresh = false
    var dockerUpdated: Date? = nil
    var fallback: String = "Waiting for btop..."
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        ansiPaletteOverride=settings.theme.ansiPalette?.compactMap(RGB.hex)
        defer{ansiPaletteOverride=nil}
        let bg = nsColor(background); bg.setFill(); NSBezierPath(rect:bounds).fill()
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

