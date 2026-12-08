import AppKit
import CoreGraphics

// App icon: a flat calm violet #5B4BC4 and ONE white hand-drawn symbol — a winding path of four stepping dots
// rising to a tick. 24-point grid, round ends, no fill, opaque (TestFlight refuses transparency). Hand-drawn,
// because Apple's licence does not allow SF Symbols in app icons.
// Run from the repo:  swift Tools/make-icon.swift
let violet = CGColor(red: 0x5B / 255.0, green: 0x4B / 255.0, blue: 0xC4 / 255.0, alpha: 1)
func symbol(_ ctx: CGContext) {
    // Four stepping dots, slightly off-true, winding up from bottom left.
    for (x, y) in [(3.4, 20.2), (9.0, 18.6), (5.6, 13.4), (10.3, 11.8)] {
        ctx.move(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x + 0.05, y: y + 0.05))
    }
    ctx.setLineWidth(2.7); ctx.strokePath()
    // The tick, ending top right.
    let t = CGMutablePath()
    t.move(to: CGPoint(x: 14.6, y: 8.6))
    t.addCurve(to: CGPoint(x: 17.6, y: 12.8), control1: CGPoint(x: 15.9, y: 9.8), control2: CGPoint(x: 16.7, y: 11.4))
    t.addCurve(to: CGPoint(x: 22.2, y: 4.0), control1: CGPoint(x: 18.8, y: 9.8), control2: CGPoint(x: 20.7, y: 6.6))
    ctx.addPath(t); ctx.setLineWidth(2.3); ctx.strokePath()
}
func draw(size: Int) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(violet); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    let s = CGFloat(size) * 0.76 / 24, off = (CGFloat(size) - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off); ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    symbol(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
try! NSBitmapImageRep(cgImage: draw(size: 1024)).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent("icon-1024.png"))
print("wrote icon to", dir.path)
