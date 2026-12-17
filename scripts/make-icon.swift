import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let canvas = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()

guard let context = CGContext(
    data: nil,
    width: canvas,
    height: canvas,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Could not create bitmap context")
}

context.setAllowsAntialiasing(true)
context.interpolationQuality = .high

let bodyRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let cornerRadius: CGFloat = 184
let bodyPath = CGPath(
    roundedRect: bodyRect,
    cornerWidth: cornerRadius,
    cornerHeight: cornerRadius,
    transform: nil
)

context.saveGState()
context.addPath(bodyPath)
context.clip()

let background = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        NSColor(calibratedRed: 0.05, green: 0.48, blue: 1.00, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.28, green: 0.28, blue: 0.92, alpha: 1).cgColor
    ] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(
    background,
    start: CGPoint(x: 110, y: 914),
    end: CGPoint(x: 914, y: 110),
    options: []
)

let highlight = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        NSColor.white.withAlphaComponent(0.20).cgColor,
        NSColor.white.withAlphaComponent(0.0).cgColor
    ] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(
    highlight,
    start: CGPoint(x: 512, y: 924),
    end: CGPoint(x: 512, y: 480),
    options: []
)

let pulse = CGMutablePath()
pulse.move(to: CGPoint(x: 185, y: 520))
pulse.addLine(to: CGPoint(x: 300, y: 520))
pulse.addLine(to: CGPoint(x: 352, y: 462))
pulse.addLine(to: CGPoint(x: 408, y: 612))
pulse.addLine(to: CGPoint(x: 462, y: 352))
pulse.addLine(to: CGPoint(x: 520, y: 664))
pulse.addLine(to: CGPoint(x: 575, y: 520))
pulse.addLine(to: CGPoint(x: 839, y: 520))

context.setLineCap(.round)
context.setLineJoin(.round)

context.setShadow(offset: .zero, blur: 34, color: NSColor.white.withAlphaComponent(0.35).cgColor)
context.setStrokeColor(NSColor.white.withAlphaComponent(0.30).cgColor)
context.setLineWidth(92)
context.addPath(pulse)
context.strokePath()

context.setShadow(offset: .zero, blur: 0, color: nil)
context.setStrokeColor(NSColor.white.cgColor)
context.setLineWidth(34)
context.addPath(pulse)
context.strokePath()

context.restoreGState()

context.addPath(bodyPath)
context.setStrokeColor(NSColor.white.withAlphaComponent(0.10).cgColor)
context.setLineWidth(3)
context.strokePath()

guard let image = context.makeImage() else {
    fatalError("Could not render icon")
}

let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("Resources/icon-1024.png")

guard let destination = CGImageDestinationCreateWithURL(
    output as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    fatalError("Could not create image destination")
}

CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Could not write icon")
}

print("Wrote \(output.path)")
