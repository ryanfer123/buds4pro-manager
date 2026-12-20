import AppKit
import Foundation

// Finder places the app and Applications alias at the ends of this arrow.
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
for scale in 1...2 {
    let size = NSSize(width: 600, height: 334)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 600 * scale, pixelsHigh: 334 * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGradient(starting: NSColor(red: 0.88, green: 0.92, blue: 1, alpha: 1),
               ending: NSColor(white: 0.99, alpha: 1))!.draw(in: NSRect(origin: .zero, size: size), angle: 90)
    func center(_ value: String, y: CGFloat, font: NSFont) {
        let label = NSAttributedString(string: value, attributes: [
            .font: font, .foregroundColor: NSColor(red: 0.09, green: 0.16, blue: 0.29, alpha: 1)])
        label.draw(at: NSPoint(x: (size.width - label.size().width) / 2, y: y))
    }
    center("Install MyBuds", y: 261, font: .systemFont(ofSize: 26, weight: .semibold))
    center("Drag MyBuds to Applications.", y: 235, font: .systemFont(ofSize: 15))
    NSColor(red: 0.1, green: 0.38, blue: 0.86, alpha: 1).setStroke()
    let arrow = NSBezierPath()
    arrow.lineWidth = 4
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 271, y: 144))
    arrow.line(to: NSPoint(x: 329, y: 144))
    arrow.move(to: NSPoint(x: 315, y: 158))
    arrow.line(to: NSPoint(x: 329, y: 144))
    arrow.line(to: NSPoint(x: 315, y: 130))
    arrow.stroke()
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "installer.png" : "installer@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: destination.appendingPathComponent(name))
}
