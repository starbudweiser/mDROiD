import AppKit
import CoreGraphics

let canvasSize = 1024
let sqSize: CGFloat = 824
let offset: CGFloat = (CGFloat(canvasSize) - sqSize) / 2.0
let radius: CGFloat = sqSize * 0.227

guard let ctx = CGContext(
    data: nil,
    width: canvasSize,
    height: canvasSize,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Cannot create CGContext")
}

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)

// 1. Flat squircle background (no shadow, no border, no gloss)
let sqRect = CGRect(x: offset, y: offset, width: sqSize, height: sqSize)
let sqPath = CGPath(roundedRect: sqRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
ctx.saveGState()
ctx.addPath(sqPath)
ctx.clip()

let colors = [
    CGColor(srgbRed: 0.180, green: 0.788, blue: 0.443, alpha: 1.0), // #2ec971
    CGColor(srgbRed: 0.075, green: 0.541, blue: 0.298, alpha: 1.0)  // #138a4c
] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
ctx.drawLinearGradient(
    gradient,
    start: CGPoint(x: offset, y: offset + sqSize),
    end: CGPoint(x: offset + sqSize, y: offset),
    options: []
)
ctx.restoreGState()

// 2. Crisp pure white (#FFFFFF) geometric Droid + macOS code-window motif
ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))

let cx = CGFloat(canvasSize) / 2.0

// Antennas (two clean rounded strokes)
ctx.saveGState()
ctx.setLineWidth(34)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: cx - 96, y: 695))
ctx.addLine(to: CGPoint(x: cx - 166, y: 805))
ctx.move(to: CGPoint(x: cx + 96, y: 695))
ctx.addLine(to: CGPoint(x: cx + 166, y: 805))
ctx.strokePath()
ctx.restoreGState()

// Droid dome head (semicircle sitting at y = 528)
let headRadius: CGFloat = 210
let headBaseY: CGFloat = 528
let headPath = CGMutablePath()
headPath.addArc(center: CGPoint(x: cx, y: headBaseY), radius: headRadius, startAngle: 0, endAngle: .pi, clockwise: false)
headPath.closeSubpath()
ctx.addPath(headPath)
ctx.fillPath()

// Cut out two eyes in background green tone so it reads cleanly in dark & light modes
ctx.saveGState()
ctx.setFillColor(CGColor(srgbRed: 0.118, green: 0.643, blue: 0.357, alpha: 1.0))
let eyeR: CGFloat = 26
ctx.fillEllipse(in: CGRect(x: cx - 88 - eyeR, y: headBaseY + 74 - eyeR, width: eyeR * 2, height: eyeR * 2))
ctx.fillEllipse(in: CGRect(x: cx + 88 - eyeR, y: headBaseY + 74 - eyeR, width: eyeR * 2, height: eyeR * 2))
ctx.restoreGState()

// Rounded body / macOS app window panel below head
let bodyW: CGFloat = 420
let bodyH: CGFloat = 250
let bodyY: CGFloat = 246
let bodyRect = CGRect(x: cx - bodyW / 2, y: bodyY, width: bodyW, height: bodyH)
let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: 52, cornerHeight: 52, transform: nil)
ctx.addPath(bodyPath)
ctx.fillPath()

// Side arms (pill capsules)
let armW: CGFloat = 68
let armH: CGFloat = 196
let armY: CGFloat = 290
let leftArm = CGPath(roundedRect: CGRect(x: cx - bodyW / 2 - 28 - armW, y: armY, width: armW, height: armH), cornerWidth: armW / 2, cornerHeight: armW / 2, transform: nil)
let rightArm = CGPath(roundedRect: CGRect(x: cx + bodyW / 2 + 28, y: armY, width: armW, height: armH), cornerWidth: armW / 2, cornerHeight: armW / 2, transform: nil)
ctx.addPath(leftArm)
ctx.addPath(rightArm)
ctx.fillPath()

// Minimalist code chevrons "< />" cut out on the body to signal Android dev testing
ctx.saveGState()
ctx.setStrokeColor(CGColor(srgbRed: 0.095, green: 0.580, blue: 0.320, alpha: 1.0))
ctx.setLineWidth(28)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
let midY = bodyY + bodyH / 2
// Left chevron <
ctx.move(to: CGPoint(x: cx - 58, y: midY + 46))
ctx.addLine(to: CGPoint(x: cx - 110, y: midY))
ctx.addLine(to: CGPoint(x: cx - 58, y: midY - 46))
// Right chevron >
ctx.move(to: CGPoint(x: cx + 58, y: midY + 46))
ctx.addLine(to: CGPoint(x: cx + 110, y: midY))
ctx.addLine(to: CGPoint(x: cx + 58, y: midY - 46))
// Center slash /
ctx.move(to: CGPoint(x: cx + 16, y: midY + 52))
ctx.addLine(to: CGPoint(x: cx - 16, y: midY - 52))
ctx.strokePath()
ctx.restoreGState()

guard let cgImg = ctx.makeImage() else { fatalError("makeImage failed") }
let rep = NSBitmapImageRep(cgImage: cgImg)
guard let pngData = rep.representation(using: .png, properties: [:]) else { fatalError("PNG encode failed") }

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets/AppIcon-1024.png"
let outURL = URL(fileURLWithPath: outPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try pngData.write(to: outURL)
print("Wrote \(outPath)")
