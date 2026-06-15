// Renders the app icon (1024x1024 PNG): a dark gradient with the tuner dial,
// needle, and in-tune marker. Run: swift Scripts/make_icon.swift <output.png>
import AppKit

let pixels = 1024
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
), let gctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fatalError("could not create bitmap context")
}
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = gctx
let ctx = gctx.cgContext
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let size = CGFloat(pixels)

// Deep vertical gradient background.
let background = CGGradient(
    colorsSpace: space,
    colors: [
        CGColor(srgbRed: 0.10, green: 0.13, blue: 0.31, alpha: 1),
        CGColor(srgbRed: 0.015, green: 0.02, blue: 0.06, alpha: 1),
    ] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(background, start: CGPoint(x: size / 2, y: size), end: CGPoint(x: size / 2, y: 0), options: [])

// Soft green glow around the dial.
let glow = CGGradient(
    colorsSpace: space,
    colors: [
        CGColor(srgbRed: 0.19, green: 0.85, blue: 0.45, alpha: 0.30),
        CGColor(srgbRed: 0.19, green: 0.85, blue: 0.45, alpha: 0),
    ] as CFArray,
    locations: [0, 1]
)!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 690), startRadius: 0, endCenter: CGPoint(x: 512, y: 690), endRadius: 430, options: [])

// Tick arc (y-up coordinates; 0 cents at top).
let center = CGPoint(x: 512, y: 430)
let radius: CGFloat = 340
ctx.setLineCap(.round)
for index in -10...10 {
    let centsValue = CGFloat(index) * 5
    let angle = (90 - Double(centsValue) * 1.2) * .pi / 180
    let isZero = index == 0
    let isMajor = index % 5 == 0
    let length: CGFloat = isZero ? 86 : (isMajor ? 56 : 30)
    let inner = radius - length / 2
    let outer = radius + length / 2
    ctx.setLineWidth(isZero ? 16 : 10)
    if isZero {
        ctx.setStrokeColor(CGColor(srgbRed: 0.20, green: 0.90, blue: 0.50, alpha: 1))
    } else {
        ctx.setStrokeColor(CGColor(gray: 1, alpha: isMajor ? 0.55 : 0.26))
    }
    ctx.move(to: CGPoint(x: center.x + inner * cos(angle), y: center.y + inner * sin(angle)))
    ctx.addLine(to: CGPoint(x: center.x + outer * cos(angle), y: center.y + outer * sin(angle)))
    ctx.strokePath()
}

// Needle, a few cents shy of center.
let needleAngle = (90 + 4.5 * 1.2) * .pi / 180
ctx.setLineWidth(26)
ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.97))
ctx.move(to: CGPoint(x: center.x + 60 * cos(needleAngle), y: center.y + 60 * sin(needleAngle)))
ctx.addLine(to: CGPoint(x: center.x + 268 * cos(needleAngle), y: center.y + 268 * sin(needleAngle)))
ctx.strokePath()

// Pivot hub.
ctx.setFillColor(CGColor(gray: 1, alpha: 0.97))
ctx.fillEllipse(in: CGRect(x: center.x - 44, y: center.y - 44, width: 88, height: 88))
ctx.setFillColor(CGColor(srgbRed: 0.04, green: 0.05, blue: 0.13, alpha: 1))
ctx.fillEllipse(in: CGRect(x: center.x - 20, y: center.y - 20, width: 40, height: 40))

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("could not encode png")
}
let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
try png.write(to: URL(fileURLWithPath: path))
print("wrote \(path) (\(png.count) bytes)")
