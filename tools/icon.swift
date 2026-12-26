import AppKit
// Draws the app icon: three spheres, from quiet to loud. Usage: swift icon.swift out.iconset
let out = CommandLine.arguments[1]; try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r); let c = NSGraphicsContext.current!.cgContext; c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    func rgb(_ a: CGFloat, _ b: CGFloat, _ d: CGFloat) -> NSColor { NSColor(srgbRed: a, green: b, blue: d, alpha: 1) }
    let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186); body.addClip()
    NSGradient(colors: [rgb(0.03, 0.035, 0.08), rgb(0.09, 0.10, 0.22)])!.draw(in: body, angle: 90)
    let ramp = [rgb(0.22, 0.40, 1), rgb(0.24, 0.80, 0.42), rgb(1, 0.17, 0.20)]
    for (x, rad, col) in [(228, 62, ramp[0]), (420, 100, ramp[1]), (696, 168, ramp[2])] as [(CGFloat, CGFloat, NSColor)] {
        let s = NSShadow(); s.shadowColor = col.withAlphaComponent(0.7); s.shadowBlurRadius = 60 * CGFloat(px) / 1024; NSGraphicsContext.saveGraphicsState(); s.set(); col.setFill(); let p = NSBezierPath(ovalIn: NSRect(x: x - rad, y: 512 - rad, width: rad * 2, height: rad * 2)); p.fill(); NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors: [col.blended(withFraction: 0.45, of: .white)!, col, col.blended(withFraction: 0.35, of: .black)!])!.draw(in: p, relativeCenterPosition: NSPoint(x: -0.38, y: 0.42))
    }
    return r.representation(using: .png, properties: [:])!
}
for s in [16, 32, 128, 256, 512] { try! draw(s).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s).png")); try! draw(s * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s)@2x.png")) }
