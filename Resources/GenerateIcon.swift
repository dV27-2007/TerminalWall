import AppKit
let output=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
func render(_ pixels:Int)->Data {
 let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
 let transform=NSAffineTransform();transform.scale(by:CGFloat(pixels)/1024);transform.concat()
 NSColor(srgbRed:0.10,green:0.15,blue:0.17,alpha:1).setFill();NSBezierPath(roundedRect:NSRect(x:92,y:130,width:840,height:802),xRadius:180,yRadius:180).fill()
 NSColor(srgbRed:0.20,green:0.36,blue:0.32,alpha:1).setFill();NSBezierPath(roundedRect:NSRect(x:120,y:92,width:812,height:800),xRadius:178,yRadius:178).fill()
 let shape=NSBezierPath(roundedRect:NSRect(x:82,y:82,width:820,height:820),xRadius:180,yRadius:180)
 let gradient=NSGradient(starting:NSColor(srgbRed:0.13,green:0.19,blue:0.20,alpha:1),ending:NSColor(srgbRed:0.06,green:0.09,blue:0.11,alpha:1))!;gradient.draw(in:shape,angle:90)
 NSColor(srgbRed:0.29,green:0.44,blue:0.42,alpha:1).setStroke();shape.lineWidth=8;shape.stroke()
 for i in 0..<3 {NSColor(srgbRed:i==0 ? 0.45:0.30,green:i==0 ? 0.84:0.42,blue:i==0 ? 0.69:0.40,alpha:1).setFill();NSBezierPath(ovalIn:NSRect(x:180+CGFloat(i)*56,y:766,width:24,height:24)).fill()}
 NSColor(srgbRed:0.50,green:0.91,blue:0.75,alpha:1).setStroke();let chevron=NSBezierPath();chevron.move(to:NSPoint(x:280,y:610));chevron.line(to:NSPoint(x:414,y:488));chevron.line(to:NSPoint(x:280,y:366));chevron.lineWidth=48;chevron.lineCapStyle = .round;chevron.lineJoinStyle = .round;chevron.stroke()
 let cursor=NSBezierPath();cursor.move(to:NSPoint(x:514,y:366));cursor.line(to:NSPoint(x:704,y:366));cursor.lineWidth=48;cursor.lineCapStyle = .round;cursor.stroke()
 NSGraphicsContext.restoreGraphicsState();return rep.representation(using:.png,properties:[:])!
}
for s in [16,32,128,256,512] {try render(s).write(to:output.appendingPathComponent("icon_\(s)x\(s).png"));try render(s*2).write(to:output.appendingPathComponent("icon_\(s)x\(s)@2x.png"))}
try render(1024).write(to:output.deletingLastPathComponent().appendingPathComponent("icon.png"))
