import AppKit

func widgetColor(_ hex:String)->NSColor {
    let c=RGB.hex(hex) ?? RGB(210,210,210)
    return NSColor(srgbRed:CGFloat(c.r)/255,green:CGFloat(c.g)/255,blue:CGFloat(c.b)/255,alpha:1)
}
final class WidgetWallpaperView:NSView {
    var configuration=Settings(),snapshot:WidgetSnapshot?,lockSurface=false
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
            NSGraphicsContext.saveGraphicsState()
            let path=NSBezierPath(roundedRect:r,xRadius:w.cornerRadius,yRadius:w.cornerRadius);path.addClip()
            NSGraphicsContext.current?.cgContext.setAlpha(w.opacity)
            widgetColor(w.background).setFill();path.fill()
            let area=r.insetBy(dx:w.padding,dy:w.padding)
            guard area.width>0,area.height>0 else{NSGraphicsContext.restoreGraphicsState();continue}
            area.clip()
            let sample=snapshot?.samples[w.id]
            var text=w.text
            switch w.kind {
            case .clock,.date:
                let formatter=DateFormatter();formatter.locale=Locale(identifier:configuration.desktop.locale);formatter.dateFormat=w.format;text=formatter.string(from:Date())
            case .text:break
            default:
                if w.needsCommand && !w.approved {text="Approval required in widget inspector"}
                else if let s=sample,s.providerKey==w.providerKey {
                    text=s.text.isEmpty ? s.state:(s.error == true ? s.state+"\n"+s.text:s.text)
                    if !SnapshotFreshness.isFresh(s.date,interval:w.refreshSeconds) {text="STALE · waiting for collector\n"+text}
                } else {text="Waiting for \(w.name)…"}
            }
            let lines=parseANSI(text)
            var size=w.fontSize
            // TUI grids scale down to fit, never crop a live terminal silently.
            if w.kind == .terminal {size=min(size,area.width/(CGFloat(w.columns)*0.61),area.height/(CGFloat(w.rows)*1.3))}
            let font=NSFont(name:w.font,size:max(1,size)) ?? NSFont.monospacedSystemFont(ofSize:max(1,size),weight:.regular)
            let step=max(ceil(font.ascender-font.descender+font.leading),size*1.26)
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
                string.draw(at:NSPoint(x:area.minX+x,y:area.minY+CGFloat(index)*step))
            }
            NSGraphicsContext.restoreGraphicsState()
            if w.borderWidth>0 {widgetColor(w.borderColor).withAlphaComponent(w.opacity).setStroke();path.lineWidth=w.borderWidth;path.stroke()}
        }
    }
}
