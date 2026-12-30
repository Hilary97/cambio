// Draws the app icon: the peso sign inside an exchange ring, in the Solarized Osaka colours of
// CambioApp/Views/Theme.swift. Blue is the cash that comes in, green is the change that goes out.
//
//   swift tools/make-icon.swift CambioApp/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let size = 1024
let center = CGPoint(x: 512, y: 512)
let radius: CGFloat = 312
let stroke: CGFloat = 64

func color(_ rgb: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
        green: CGFloat((rgb >> 8) & 0xFF) / 255,
        blue: CGFloat(rgb & 0xFF) / 255,
        alpha: 1
    )
}

// No alpha channel: the App Store refuses an icon that has one.
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!

let background = CGGradient(
    colorsSpace: space, colors: [color(0x073541), color(0x00141A)] as CFArray, locations: [0, 1]
)!
context.drawLinearGradient(
    background, start: CGPoint(x: 0, y: size), end: .zero, options: []
)

func point(_ degrees: CGFloat, _ distance: CGFloat) -> CGPoint {
    let angle = degrees * .pi / 180
    return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
}

/// A clockwise arc that ends in an arrowhead. Angles are in degrees, counterclockwise from the right.
func arrow(from start: CGFloat, to end: CGFloat, _ fill: CGColor) {
    let headAngle: CGFloat = 24
    context.setStrokeColor(fill)
    context.setFillColor(fill)
    context.setLineWidth(stroke)
    context.addArc(
        center: center, radius: radius,
        startAngle: start * .pi / 180, endAngle: (end + headAngle - 1) * .pi / 180, clockwise: true
    )
    context.strokePath()
    context.move(to: point(end + headAngle, radius + 78))
    context.addLine(to: point(end + headAngle, radius - 78))
    context.addLine(to: point(end - 2, radius))
    context.closePath()
    context.fillPath()
}

arrow(from: 200, to: 40, color(0x268BD3))
arrow(from: 20, to: -140, color(0x859900))

let peso = NSAttributedString(string: "$", attributes: [
    .font: NSFont(name: "Helvetica-Bold", size: 400)!,
    .foregroundColor: NSColor(cgColor: color(0xFDF6E2))!
])
let line = CTLineCreateWithAttributedString(peso)
let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
context.textPosition = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
CTLineDraw(line, context)

let image = NSBitmapImageRep(cgImage: context.makeImage()!)
try image.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
