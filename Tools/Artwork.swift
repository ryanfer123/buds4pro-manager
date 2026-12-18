// Original vector art for the macOS app, drawn in a 1024 point grid.
// Run bash Tools/artwork.sh on macOS to export all resources.
import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16)/255, green: CGFloat((hex >> 8)&255)/255,
            blue: CGFloat(hex&255)/255, alpha: alpha)
}
func render(_ size: Int, _ name: String, draw: (CGContext) -> Void) throws {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(size)/1024
    c.translateBy(x: 0, y: CGFloat(size))
    c.scaleBy(x: scale, y: -scale)
    draw(c)
    let data = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath:name))
}
func shape(_ x:CGFloat, _ y:CGFloat, _ w:CGFloat, _ h:CGFloat, _ r:CGFloat) -> CGPath {
    CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil)
}
func oval(_ x:CGFloat, _ y:CGFloat, _ w:CGFloat, _ h:CGFloat) -> CGPath {
    CGPath(ellipseIn:CGRect(x:x,y:y,width:w,height:h),transform:nil)
}
func fill(_ c:CGContext,_ path:CGPath,_ shade:CGColor) {
    c.addPath(path); c.setFillColor(shade); c.fillPath()
}
func ramp(_ c:CGContext, _ path:CGPath, _ shades:[Int], _ a:CGPoint, _ b:CGPoint, radial:Bool = false) {
    c.saveGState(); c.addPath(path); c.clip()
    let gradient = CGGradient(colorsSpace:nil,colors:shades.map{color($0)} as CFArray,locations:nil)!
    let opts:CGGradientDrawingOptions = [.drawsBeforeStartLocation,.drawsAfterEndLocation]
    if radial {
        c.drawRadialGradient(gradient,startCenter:a,startRadius:0,endCenter:a,endRadius:b.x,options:opts)
    } else { c.drawLinearGradient(gradient,start:a,end:b,options:opts) }
    c.restoreGState()
}
func bud(_ c:CGContext, mirror:Bool) {
    c.saveGState()
    c.translateBy(x:512,y:512)
    c.scaleBy(x:mirror ? -1 : 1, y:1)
    c.translateBy(x:-204,y:0)
    c.rotate(by:0.16)
    c.scaleBy(x:0.94,y:0.94)
    c.saveGState()
    c.setShadow(offset: CGSize(width:0,height:-18),blur:34,color:color(0x000f40,0.55))
    fill(c,oval(-110,-265,260,260),color(0x536b95))
    fill(c,shape(-96,-245,132,530,66),color(0x536b95))
    c.restoreGState()
    ramp(c,shape(53,-194,142,141,61),[0xe6f3ff,0xa0b4ce,0x425478,0x1b2f50],.init(x:125,y:-190),.init(x:128,y:-53))
    ramp(c,oval(-123,-278,295,292),[0xffffff,0xe5f6ff,0xa5bcdd,0x526a93,0x112747,0x6b88ad],
         .init(x:35,y:-252),.init(x:281,y:0),radial:true)
    ramp(c,shape(-105,-252,148,548,74),[0xb6c8e2,0x46668b,0x1f3656,0xc3dafa],.init(x:-105,y:0),.init(x:43,y:0))
    ramp(c,shape(-102,-249,132,538,66),[0xf8fcff,0x8097b9,0xeaf6ff,0xb4c7dc,0x5d7296],.init(x:-102,y:0),.init(x:30,y:0))
    ramp(c,shape(-93,-242,112,519,56),[0xffffff,0xcbddec,0xffffff,0xbacde1,0xeaf4ff],.init(x:4,y:-242),.init(x:-65,y:272))
    ramp(c,oval(-71,-219,68,69),[0x72859e,0xffffff],.init(x:-34,y:-219),.init(x:-34,y:-150))
    fill(c,oval(-66,-214,58,58),color(0x10223c))
    for i in -4...4 { for j in -4...4 where i*i+j*j <= 16 {
        fill(c,oval(CGFloat(-39+i*6),CGFloat(-187+j*6),3.5,3.5),color(0x8096ac))
    }}
    fill(c,shape(-56,220,39,11,5),color(0x50688c))
    c.restoreGState()
}
func icon(_ c:CGContext) {
    let path = CGMutablePath()
    for k in 0..<4 {
        var t = CGAffineTransform(translationX:512,y:512).rotated(by:CGFloat(k)*CGFloat.pi/2)
        t = t.translatedBy(x:-512,y:-512)
        if k == 0 { path.move(to:.init(x:512,y:92)) }
        path.addLine(to:CGPoint(x:630,y:92).applying(t))
        path.addCurve(to:CGPoint(x:932,y:394).applying(t),control1:CGPoint(x:873,y:92).applying(t),control2:CGPoint(x:932,y:151).applying(t))
        path.addLine(to:CGPoint(x:932,y:512).applying(t))
    }
    path.closeSubpath()
    c.saveGState()
    c.setShadow(offset: CGSize(width:0,height:-14),blur:25,color:color(0x061332,0.31))
    fill(c,path,color(0x10265d))
    c.restoreGState()
    ramp(c,path,[0x8be9ff,0x278bfa,0x174be0,0x102789,0x060e36],.init(x:460,y:38),.init(x:961,y:0),radial:true)
    c.saveGState(); c.addPath(path); c.clip()
    for n in 0..<13 {
        let d = CGFloat(n)*19
        c.addEllipse(in:CGRect(x:-281-d,y:129-d,width:1586+2*d,height:574+2*d))
        c.setStrokeColor(color(0x73edff,0.34-CGFloat(n)*0.023)); c.setLineWidth(n == 0 ? 6 : 3); c.strokePath()
    }
    c.addPath(path); c.setStrokeColor(color(0xffffff,0.44)); c.setLineWidth(10); c.strokePath()
    c.restoreGState()
    bud(c,mirror:false); bud(c,mirror:true)
}
for size in [16,32,128,256,512] {
    for scale in 1...2 {
        let suffix = scale == 2 ? "@2x" : ""
        try render(size*scale,".build/BudsPanel.iconset/icon_\(size)x\(size)\(suffix).png",draw:icon)
    }
}
try render(640,"Sources/Resources/BudsPair.png") { c in
    c.translateBy(x:512,y:512); c.scaleBy(x:1.15,y:1.15); c.translateBy(x:-512,y:-512)
    bud(c,mirror:false); bud(c,mirror:true)
}
