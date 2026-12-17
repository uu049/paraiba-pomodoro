import AppKit
import Foundation

let size = 1024
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "icon-1024.png"

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("Could not allocate bitmap\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else {
    fputs("Could not create graphics context\n", stderr)
    exit(1)
}
NSGraphicsContext.current = graphics
graphics.imageInterpolation = .high
graphics.shouldAntialias = true

// Full-bleed rounded tile in the electric blue-green "Paraíba" palette.
let tileRect = NSRect(x: 78, y: 78, width: 868, height: 868)
let tile = NSBezierPath(roundedRect: tileRect, xRadius: 204, yRadius: 204)
tile.addClip()

let gradient = NSGradient(colors: [
    NSColor(srgbRed: 0.39, green: 0.99, blue: 0.91, alpha: 1),
    NSColor(srgbRed: 0.09, green: 0.86, blue: 0.84, alpha: 1),
    NSColor(srgbRed: 0.00, green: 0.61, blue: 0.77, alpha: 1)
])!
gradient.draw(in: tile, angle: 45)

// Soft light bloom in the upper-left corner.
NSColor.white.withAlphaComponent(0.14).setFill()
NSBezierPath(ovalIn: NSRect(x: -170, y: 500, width: 940, height: 720)).fill()

// A restrained inner edge keeps the tile crisp on both light and dark docks.
NSColor.white.withAlphaComponent(0.20).setStroke()
let innerEdge = NSBezierPath(
    roundedRect: tileRect.insetBy(dx: 5, dy: 5),
    xRadius: 199,
    yRadius: 199
)
innerEdge.lineWidth = 7
innerEdge.stroke()

// Clock face.
let center = NSPoint(x: 512, y: 488)
let ringRect = NSRect(x: center.x - 248, y: center.y - 248, width: 496, height: 496)
let ring = NSBezierPath(ovalIn: ringRect)
ring.lineWidth = 64
ring.lineCapStyle = .round
NSColor.white.withAlphaComponent(0.96).setStroke()
ring.stroke()

// Four small marks echo the segmented progress bar inside the app.
for angleDeg in [0.0, 90.0, 180.0, 270.0] {
    let a = angleDeg * .pi / 180.0
    let inner: CGFloat = 192
    let outer: CGFloat = 212
    let p1 = NSPoint(x: center.x + cos(a) * inner, y: center.y + sin(a) * inner)
    let p2 = NSPoint(x: center.x + cos(a) * outer, y: center.y + sin(a) * outer)
    let tick = NSBezierPath()
    tick.move(to: p1)
    tick.line(to: p2)
    tick.lineWidth = 12
    tick.lineCapStyle = .round
    NSColor(srgbRed: 0.02, green: 0.47, blue: 0.56, alpha: 0.62).setStroke()
    tick.stroke()
}

// Clock hands.
let handsColor = NSColor.white.withAlphaComponent(0.98)
handsColor.setStroke()

let hourHand = NSBezierPath()
hourHand.move(to: center)
hourHand.line(to: NSPoint(x: center.x, y: center.y + 120))
hourHand.lineWidth = 34
hourHand.lineCapStyle = .round
hourHand.stroke()

let minuteAngle = 120.0 * .pi / 180.0
let minuteHand = NSBezierPath()
minuteHand.move(to: center)
minuteHand.line(to: NSPoint(
    x: center.x + sin(minuteAngle) * 164,
    y: center.y + cos(minuteAngle) * 164
))
minuteHand.lineWidth = 30
minuteHand.lineCapStyle = .round
minuteHand.stroke()

// The centre pin uses the tile colour, tying the clock together.
NSColor(srgbRed: 0.04, green: 0.69, blue: 0.75, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: center.x - 23, y: center.y - 23, width: 46, height: 46)).fill()

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Could not encode PNG\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")
