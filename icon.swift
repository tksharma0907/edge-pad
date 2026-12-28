// Draws the app icon into AppIcon.iconset (run by build.sh).
import AppKit

func box(_ r: NSRect, _ radius: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill()
}
func render(_ px: Int, _ name: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform()
    t.scale(by: CGFloat(px) / 1024)
    t.concat()
    let bg = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(red: 0.10, green: 0.11, blue: 0.20, alpha: 1),
               ending: NSColor(red: 0.25, green: 0.27, blue: 0.48, alpha: 1))!.draw(in: bg, angle: 90)
    box(NSRect(x: 212, y: 282, width: 600, height: 460), 70, NSColor(white: 1, alpha: 0.14))
    // Left (brightness) and right (volume) sliders
    for (x, level, color) in [(CGFloat(250), CGFloat(230), NSColor.systemOrange), (690, 300, NSColor.systemTeal)] {
        box(NSRect(x: x, y: 320, width: 84, height: 384), 42, NSColor(white: 1, alpha: 0.16))
        box(NSRect(x: x, y: 320, width: 84, height: level), 42, color)
        box(NSRect(x: x - 6, y: 320 + level - 70, width: 96, height: 96), 48, .white)
    }
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "AppIcon.iconset/\(name).png"))
}
try! FileManager.default.createDirectory(atPath: "AppIcon.iconset", withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    render(s, "icon_\(s)x\(s)")
    render(s * 2, "icon_\(s)x\(s)@2x")
}
