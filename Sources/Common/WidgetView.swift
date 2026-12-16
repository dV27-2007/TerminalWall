import AppKit

func widgetColor(_ hex:String)->NSColor {
    let c=RGB.hex(hex) ?? RGB(210,210,210)
    return NSColor(srgbRed:CGFloat(c.r)/255,green:CGFloat(c.g)/255,blue:CGFloat(c.b)/255,alpha:1)
}
final class WidgetWallpaperView:NSView {
    var configuration=Settings(),snapshot:WidgetSnapshot?,lockSurface=false
    var previewOnly=false
    var resolved=[String:NSRect]()
    var originFrames=[String:LayoutRect]()
    func recordRegion(_ widget:Widget,_ rect:NSRect?) {
        guard let from=originFrames[widget.id],let rect else{return}
        let to=(lockSurface ? widget.lockFrame:widget.frame).clamped()
        let sx=to.width/from.width,sy=to.height/from.height
        resolved[widget.id]=NSRect(x:to.x*bounds.width+(rect.minX-from.x*bounds.width)*sx,
                                   y:to.y*bounds.height+(rect.minY-from.y*bounds.height)*sy,
                                   width:rect.width*sx,height:rect.height*sy)
    }
    static var classicPainter:((WidgetWallpaperView,Widget,WidgetSample?)->Void)?
    private var stamps=[String:String]()
    private var formatters=[String:DateFormatter]()
    private var parsed=[String:(String,[[Span]])]()
    private func dateText(_ w:Widget)->String {
        let key=configuration.desktop.locale+"|"+w.format
        if let f=formatters[key] {return f.string(from:Date())}
        let f=DateFormatter();f.locale=Locale(identifier:configuration.desktop.locale);f.dateFormat=w.format
        if formatters.count>64 {formatters.removeAll()}
        formatters[key]=f;return f.string(from:Date())
    }
    func refresh(_ value:Settings,_ data:WidgetSnapshot?,reset:Bool) {
        configuration=value;snapshot=data
        if reset {originFrames.removeAll();resolved.removeAll();stamps.removeAll();parsed.removeAll();formatters.removeAll();needsDisplay=true}
        for w in value.widgets ?? [] where w.enabled && (lockSurface ? w.lock:w.desktop) {
            let stamp:String
            switch w.kind {
            case .text:continue
            case .clock,.date:
                if w.presentation == .dial {stamp=String(Int(Date().timeIntervalSince1970))}
                else if w.presentation == .month {stamp=String(Calendar.current.startOfDay(for:Date()).timeIntervalSince1970)}
                else {stamp=dateText(w)+(w.classicRole == .clock ? String(Calendar.current.component(.day,from:Date())):"")}
            default:
                guard let sample=data?.samples[w.id],sample.providerKey==w.providerKey else{
                    if stamps.removeValue(forKey:w.id) != nil {needsDisplay=true}
                    continue
                }
                let stale=SnapshotFreshness.isFresh(sample.date,interval:w.refreshSeconds) ? "0":"1"
                let page=w.classicRole == .panel ? String(Int(Date().timeIntervalSince1970/(lockSurface ? value.lock.pageSeconds:value.desktop.pageSeconds))):""
                stamp=stale+page+(sample.error==true ? "error":"ok")+"|"+sample.state+"|"+sample.text
            }
            if stamps[w.id] != stamp {
                stamps[w.id]=stamp
                if w.classicRole != nil {needsDisplay=true;continue}
                let f=lockSurface ? w.lockFrame:w.frame
                let pad=max(2,w.borderWidth*max(1,bounds.width/1440)+2)
                setNeedsDisplay(NSRect(x:f.x*bounds.width,y:f.y*bounds.height,width:f.width*bounds.width,height:f.height*bounds.height).insetBy(dx:-pad,dy:-pad))
            }
        }
    }
    override var isFlipped:Bool {true}
    override func draw(_ dirtyRect:NSRect){
        widgetColor(configuration.theme.background).setFill();bounds.fill()
        if lockSurface {NSGraphicsContext.saveGraphicsState();NSRect(x:0,y:bounds.height*0.2,width:bounds.width,height:bounds.height*0.68).clip()}
        defer {if lockSurface {NSGraphicsContext.restoreGraphicsState()}}
        ansiPaletteOverride=configuration.theme.ansiPalette?.compactMap(RGB.hex)
        defer{ansiPaletteOverride=nil}
        for item in configuration.widgets ?? [] where item.enabled && (lockSurface ? item.lock:item.desktop) {
            var w=item
            // Keep draft previews bounded while an inspector field is temporarily outside its valid range.
            w.fontSize=min(120,max(4,w.fontSize));w.padding=min(80,max(0,w.padding));w.opacity=min(1,max(0,w.opacity));w.borderWidth=min(10,max(0,w.borderWidth));w.cornerRadius=min(80,max(0,w.cornerRadius))
            let f=(lockSurface ? w.lockFrame:w.frame).clamped()
            let r=NSRect(x:bounds.width*f.x,y:bounds.height*f.y,width:bounds.width*f.width,height:bounds.height*f.height)
            if let role=w.classicRole,let paint=Self.classicPainter,!(role == .clock && (lockSurface || w.presentation == .dial)),!(role == .panel && w.kind == .command && lockSurface) {
                let sample=snapshot?.samples[w.id]
                paint(self,w,sample?.providerKey==w.providerKey ? sample:nil)
                continue
            }
            if !dirtyRect.intersects(r.insetBy(dx:-12,dy:-12)){continue}
            if w.presentation != nil {
                let scale=min(bounds.width/1440,bounds.height/900)
                w.fontSize*=scale;w.padding*=scale;w.cornerRadius*=scale;w.borderWidth*=scale
            }
            NSGraphicsContext.saveGraphicsState()
            let path=NSBezierPath(roundedRect:r,xRadius:w.cornerRadius,yRadius:w.cornerRadius)
            defer {
                NSGraphicsContext.restoreGraphicsState()
                if w.borderWidth>0 {widgetColor(w.borderColor).withAlphaComponent(w.opacity).setStroke();path.lineWidth=w.borderWidth;path.stroke()}
            }
            path.addClip()
            NSGraphicsContext.current?.cgContext.setAlpha(w.opacity)
            widgetColor(w.background).setFill();path.fill()
            let area=r.insetBy(dx:w.padding,dy:w.padding)
            guard area.width>0,area.height>0 else{continue}
            area.clip()
            if w.presentation == .dial && w.kind == .clock {
                drawDial(area,w);continue
            }
            if w.presentation == .month && w.kind == .date {
                drawMonth(area,w);continue
            }
            let sample=snapshot?.samples[w.id]
            var text=w.text
            switch w.kind {
            case .clock,.date:
                text=dateText(w)
            case .text:break
            default:
                if w.needsCommand && !w.approved {text="Approval required in widget inspector"}
                else if let s=sample,s.providerKey==w.providerKey {
                    text=s.text.isEmpty ? s.state:(s.error == true ? s.state+"\n"+s.text:s.text)
                    if !SnapshotFreshness.isFresh(s.date,interval:w.refreshSeconds) {text="STALE · waiting for collector\n"+text}
                } else {text="Waiting for \(w.name)…"}
            }
            let lines:[[Span]]
            if let pair=parsed[w.id],pair.0==text {lines=pair.1}
            else {lines=parseANSI(text);if text.utf8.count<64000 {parsed[w.id]=(text,lines)}}
            var size=w.fontSize
            // TUI grids scale down to fit, never crop a live terminal silently.
            if w.kind == .terminal {size=min(size,area.width/(CGFloat(w.columns)*0.61),area.height/(CGFloat(w.rows)*1.3))}
            if w.presentation != nil && [.clock,.date,.text,.metrics].contains(w.kind) {
                let test=NSFont(name:w.font,size:max(1,size)) ?? NSFont.systemFont(ofSize:max(1,size))
                let longest=lines.map{($0.map(\.text).joined() as NSString).size(withAttributes:[.font:test]).width}.max() ?? 0
                size*=min(1,area.width/max(1,longest),area.height/max(1,CGFloat(lines.count)*size*1.32))
            }
            let font=NSFont(name:w.font,size:max(1,size)) ?? NSFont.monospacedSystemFont(ofSize:max(1,size),weight:.regular)
            let step=max(ceil(font.ascender-font.descender+font.leading),size*1.26)
            let center=w.presentation != nil && [.clock,.date,.text,.metrics].contains(w.kind)
            let startY=area.minY+(center ? max(0,(area.height-step*CGFloat(lines.count))/2):0)
            for (index,line) in lines.prefix(Int(area.height/max(1,step))+1).enumerated() {
                let string=NSMutableAttributedString()
                for span in line {
                    let normal=span.style.fg==Style().fg
                    let c=span.style.reverse ? span.style.bg:span.style.fg
                    let fg=normal ? widgetColor(w.foreground):NSColor(srgbRed:CGFloat(c.r)/255,green:CGFloat(c.g)/255,blue:CGFloat(c.b)/255,alpha:span.style.dim ? 0.6:1)
                    let styled=span.style.bold ? NSFontManager.shared.convert(font,toHaveTrait:.boldFontMask):font
                    var attrs:[NSAttributedString.Key:Any]=[.font:styled,.foregroundColor:fg]
                    let bg=span.style.reverse ? span.style.fg:span.style.bg
                    if bg != RGB(0,0,0) {attrs[.backgroundColor]=NSColor(srgbRed:CGFloat(bg.r)/255,green:CGFloat(bg.g)/255,blue:CGFloat(bg.b)/255,alpha:1)}
                    string.append(NSAttributedString(string:span.text,attributes:attrs))
                }
                let x=w.alignment=="center" ? max(0,(area.width-string.size().width)/2):w.alignment=="right" ? max(0,area.width-string.size().width):0
                string.draw(at:NSPoint(x:area.minX+x,y:startY+CGFloat(index)*step))
            }
        }
    }

    private func drawDial(_ area:NSRect,_ widget:Widget) {
        let radius=min(area.width,area.height)/2
        let ink=widgetColor(widget.foreground),accent=widgetColor(configuration.theme.accent)
        func point(_ tick:Double,_ length:Double)->NSPoint {
            let angle=tick*Double.pi/30
            return NSPoint(x:area.midX+sin(angle)*radius*length,y:area.midY-cos(angle)*radius*length)
        }
        func line(_ tick:Double,_ from:Double,_ to:Double,_ width:Double,_ color:NSColor) {
            let path=NSBezierPath()
            path.move(to:point(tick,from));path.line(to:point(tick,to));path.lineWidth=radius*width
            path.lineCapStyle = .round;color.setStroke();path.stroke()
        }
        for i in 0..<60 {
            let major=i%5==0
            line(Double(i),major ? 0.84:0.93,0.96,major ? 0.023:0.009,major ? ink:ink.withAlphaComponent(0.45))
        }
        let t=Calendar.current.dateComponents([.hour,.minute,.second],from:Date())
        let m=Double(t.minute ?? 0)+Double(t.second ?? 0)/60
        line(Double(t.hour ?? 0)*5+m/12,0,0.49,0.065,ink)
        line(m,0,0.73,0.043,ink)
        line(Double(t.second ?? 0),-0.16,0.79,0.014,accent)
        accent.setFill()
        NSBezierPath(ovalIn:NSRect(x:area.midX-radius*0.042,y:area.midY-radius*0.042,width:radius*0.084,height:radius*0.084)).fill()
    }

    private func drawMonth(_ area:NSRect,_ widget:Widget) {
        var cal=Calendar(identifier:.gregorian)
        cal.locale=Locale(identifier:configuration.desktop.locale)
        let now=Date(),today=cal.component(.day,from:now)
        guard let month=cal.dateInterval(of:.month,for:now),let days=cal.range(of:.day,in:.month,for:now) else{return}
        let first=(cal.component(.weekday,from:month.start)+5)%7
        let dx=area.width/7,dy=area.height/7,unit=min(dx,dy),size=min(widget.fontSize,unit*0.51)
        let ink=widgetColor(widget.foreground),accent=widgetColor(configuration.theme.accent)
        func cell(_ label:String,_ column:Int,_ row:Int,highlight:Bool=false) {
            let x=area.minX+(CGFloat(column)+0.5)*dx,y=area.minY+(CGFloat(row)+0.5)*dy
            if highlight {
                accent.setFill()
                NSBezierPath(ovalIn:NSRect(x:x-unit*0.46,y:y-unit*0.46,width:unit*0.92,height:unit*0.92)).fill()
            }
            let color=highlight ? widgetColor(widget.background):(row==0 ? accent:ink)
            let font=NSFont.monospacedDigitSystemFont(ofSize:max(1,size),weight:highlight ? .bold:.medium)
            let text=NSAttributedString(string:label,attributes:[.font:font,.foregroundColor:color])
            text.draw(at:NSPoint(x:x-text.size().width/2,y:y-text.size().height/2))
        }
        let names=cal.veryShortStandaloneWeekdaySymbols
        for i in 0..<7 {cell(names[(i+1)%7],i,0)}
        for day in days {let pos=first+day-1;cell(String(day),pos%7,1+pos/7,highlight:day==today)}
    }
}
