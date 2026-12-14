import Foundation
struct RGB: Equatable { var r: Int; var g: Int; var b: Int
    init(_ r:Int,_ g:Int,_ b:Int) { self.r=r;self.g=g;self.b=b }
}
struct Style: Equatable {
    var fg = RGB(210,210,210), bg = RGB(0,0,0)
    var bold=false, dim=false, reverse=false
}
struct Span: Equatable { var text:String; var style:Style }
var ansiPaletteOverride:[RGB]?
func palette(_ i:Int) -> RGB {
    let base=[RGB(0,0,0),RGB(205,49,49),RGB(13,188,121),RGB(229,229,16),RGB(36,114,200),RGB(188,63,188),RGB(17,168,205),RGB(229,229,229),RGB(102,102,102),RGB(241,76,76),RGB(35,209,139),RGB(245,245,67),RGB(59,142,234),RGB(214,112,214),RGB(41,184,219),RGB(255,255,255)]
    if i<0 || i>255 { return RGB(210,210,210) }
    if i<16 { return ansiPaletteOverride?[i] ?? base[i] }
    if i>=232 { let x=8+(i-232)*10;return RGB(x,x,x) }
    let p=i-16, c=[0,95,135,175,215,255]; return RGB(c[p/36],c[(p/6)%6],c[p%6])
}
func applySGR(_ sequence:String, _ style:inout Style) {
    // tmux emits SGR in semicolon notation; also normalize common colon notation.
    let normalized=sequence.replacingOccurrences(of: "::", with: ":").replacingOccurrences(of: ":", with: ";")
    let codes=normalized.split(separator:";",omittingEmptySubsequences:false).map{Int($0) ?? 0}
    var i=0
    while i<codes.count {
        let n=codes[i]; i+=1
        switch n {
        case 0:style=Style()
        case 1:style.bold=true
        case 2:style.dim=true
        case 7:style.reverse=true
        case 22:style.bold=false;style.dim=false
        case 27:style.reverse=false
        case 30...37:style.fg=palette(n-30)
        case 40...47:style.bg=palette(n-40)
        case 90...97:style.fg=palette(n-90+8)
        case 100...107:style.bg=palette(n-100+8)
        case 39:style.fg=Style().fg
        case 49:style.bg=Style().bg
        case 38,48:
            guard i<codes.count else {break}
            let mode=codes[i];i+=1
            var color:RGB?=nil
            if mode==5,i<codes.count {color=palette(codes[i]);i+=1}
            else if mode==2,i+2<codes.count {color=RGB(max(0,min(255,codes[i])),max(0,min(255,codes[i+1])),max(0,min(255,codes[i+2])));i+=3}
            if let color=color {if n==38 {style.fg=color}else{style.bg=color}}
        default:break
        }
    }
}
func parseANSI(_ input:String)->[[Span]] {
    var lines:[[Span]]=[[]], style=Style(), text=""
    func flush(){if !text.isEmpty {lines[lines.count-1].append(Span(text:text,style:style));text=""}}
    let scalars=Array(input.unicodeScalars);var i=0
    while i<scalars.count {
        let u=scalars[i];i+=1
        if u.value==27 {
            flush();guard i<scalars.count else {break}
            let next=scalars[i];i+=1
            if next=="[" { var params="";while i<scalars.count {let c=scalars[i];i+=1;if c.value>=0x40 && c.value<=0x7e {if c=="m" {applySGR(params,&style)};break};params.unicodeScalars.append(c)} }
            else if next=="]" {while i<scalars.count {let c=scalars[i];i+=1;if c.value==7{break};if c.value==27 && i<scalars.count && scalars[i]=="\\" {i+=1;break}}}
            else if next=="(" || next==")" {if i<scalars.count {i+=1}}
        } else if u=="\n" {flush();lines.append([])} else if u.value>=32 && u.value != 127 {text.unicodeScalars.append(u)}
    }
    flush();if lines.count>1 && lines.last?.isEmpty==true {lines.removeLast()};return lines
}
