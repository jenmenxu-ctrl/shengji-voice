import Cocoa
let folder=URL(fileURLWithPath:"AppIcon.iconset")
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
for v in [16,32,128,256,512] {
 for scale in [1,2] {
 let n=v*scale
 let b=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.saveGraphicsState()
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:b)
 let c=NSGraphicsContext.current!.cgContext
 c.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
 let r=NSRect(x:88,y:88,width:848,height:848)
 let outer=NSBezierPath(roundedRect:r,xRadius:191,yRadius:191)
 NSGradient(starting:NSColor(red:0.1,green:0.22,blue:0.23,alpha:1),ending:NSColor(red:0.025,green:0.057,blue:0.079,alpha:1))!.draw(in:outer,angle:75)
 NSColor(white:1,alpha:0.18).setStroke();outer.lineWidth=7;outer.stroke()
 let mint=NSColor(red:0.4,green:0.96,blue:0.79,alpha:1)
 for (i,h) in [104,240,464,198,356,254,110].enumerated(){
 (i==3 ? NSColor(red:1,green:0.74,blue:0.37,alpha:1):mint).setFill()
 NSBezierPath(roundedRect:NSRect(x:CGFloat(217+i*88),y:CGFloat(512-h/2),width:62,height:CGFloat(h)),xRadius:31,yRadius:31).fill()
 }
 NSGraphicsContext.restoreGraphicsState()
 try b.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("icon_\(v)x\(v)"+(scale==2 ? "@2x":"")+".png"))
 }
}
