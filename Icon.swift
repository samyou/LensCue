import AppKit

func tint(_ r: CGFloat,_ g: CGFloat,_ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: 1)
}
func rounded(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double) -> NSBezierPath {
    NSBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}
func drawMark() {
    let tile = rounded(100, 100, 824, 824, 190)
    NSGraphicsContext.saveGraphicsState()
    let shade = NSShadow()
    shade.shadowColor = NSColor.black.withAlphaComponent(0.22)
    shade.shadowBlurRadius = 24
    shade.shadowOffset = NSSize(width: 0, height: -14)
    shade.set()
    tint(35,40,45).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: tint(16,20,26), ending: tint(55,62,69))!.draw(in: tile,angle: 80)
    NSColor.white.withAlphaComponent(0.17).setStroke()
    tile.lineWidth = 5
    tile.stroke()
    let lens = rounded(393,787,238,64,32)
    tint(10,14,17).setFill()
    lens.fill()
    tint(132,248,206).setFill()
    NSBezierPath(ovalIn: CGRect(x: 495,y: 802,width: 34,height: 34)).fill()
    let mint = NSGradient(starting: tint(65,219,191), ending: tint(174,255,205))!
    let cue = NSBezierPath()
    cue.move(to: CGPoint(x: 216,y: 687))
    cue.curve(to: CGPoint(x: 251,y: 707), controlPoint1: CGPoint(x: 216,y: 708), controlPoint2: CGPoint(x: 235,y: 716))
    cue.line(to: CGPoint(x: 346,y: 646))
    cue.curve(to: CGPoint(x: 346,y: 604), controlPoint1: CGPoint(x: 364,y: 635), controlPoint2: CGPoint(x: 364,y: 615))
    cue.line(to: CGPoint(x: 251,y: 543))
    cue.curve(to: CGPoint(x: 216,y: 563), controlPoint1: CGPoint(x: 235,y: 534), controlPoint2: CGPoint(x: 216,y: 542))
    cue.close()
    mint.draw(in: cue, angle: 90)
    mint.draw(in: rounded(404,582,413,86,43),angle: 90)
    NSColor.white.withAlphaComponent(0.92).setFill()
    rounded(216,427,601,76,38).fill()
    NSColor.white.withAlphaComponent(0.52).setFill()
    rounded(216,279,434,76,38).fill()
}
for base in [16,32,128,256,512] {
    for mult in [1,2] {
        let n = base*mult
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n,pixelsHigh: n,bitsPerSample: 8,samplesPerPixel: 4,hasAlpha: true,isPlanar: false,colorSpaceName: .deviceRGB,bytesPerRow: 0,bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let t = NSAffineTransform()
        t.scale(by: CGFloat(n)/1024)
        t.concat()
        drawMark()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(base)x\(base)" + (mult == 1 ? "" : "@2x") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name))
    }
}
