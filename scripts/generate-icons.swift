import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

func drawIcon(to url: URL, colors: [CGColor], monochrome: Bool = false) throws {
    let size = 1024
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        throw CocoaError(.fileWriteUnknown)
    }
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 1024, y: 1024), options: [])

    let white = CGColor(red: 0.96, green: 0.99, blue: 1, alpha: 1)
    let accent = monochrome ? white : CGColor(red: 0.45, green: 0.96, blue: 0.91, alpha: 1)
    let body = CGRect(x: 210, y: 335, width: 545, height: 355)
    context.setLineWidth(42)
    context.setLineJoin(.round)
    context.setStrokeColor(white)
    context.addPath(CGPath(roundedRect: body, cornerWidth: 74, cornerHeight: 74, transform: nil))
    context.strokePath()

    context.setFillColor(white)
    context.addPath(CGPath(roundedRect: CGRect(x: 755, y: 435, width: 68, height: 155), cornerWidth: 24, cornerHeight: 24, transform: nil))
    context.fillPath()

    for x in [282.0, 438.0, 594.0] {
        context.setFillColor(accent)
        context.addPath(CGPath(roundedRect: CGRect(x: x, y: 408, width: 98, height: 210), cornerWidth: 27, cornerHeight: 27, transform: nil))
        context.fillPath()
    }

    let bolt = CGMutablePath()
    bolt.move(to: CGPoint(x: 541, y: 620))
    bolt.addLine(to: CGPoint(x: 459, y: 500))
    bolt.addLine(to: CGPoint(x: 511, y: 500))
    bolt.addLine(to: CGPoint(x: 486, y: 406))
    bolt.addLine(to: CGPoint(x: 581, y: 535))
    bolt.addLine(to: CGPoint(x: 526, y: 535))
    bolt.closeSubpath()
    context.setFillColor(colors[0])
    context.addPath(bolt)
    context.fillPath()

    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let ios = root.appending(path: "BatteryHub/Assets.xcassets/AppIcon.appiconset")
let watch = root.appending(path: "BatteryHub Watch App/Assets.xcassets/AppIcon.appiconset")
try drawIcon(to: ios.appending(path: "AppIcon.png"), colors: [CGColor(red: 0.05, green: 0.11, blue: 0.31, alpha: 1), CGColor(red: 0.08, green: 0.69, blue: 0.77, alpha: 1)])
try drawIcon(to: ios.appending(path: "AppIcon-dark.png"), colors: [CGColor(red: 0.02, green: 0.04, blue: 0.14, alpha: 1), CGColor(red: 0.12, green: 0.37, blue: 0.58, alpha: 1)])
try drawIcon(to: ios.appending(path: "AppIcon-tinted.png"), colors: [CGColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 1), CGColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 1)], monochrome: true)
try drawIcon(to: watch.appending(path: "AppIcon.png"), colors: [CGColor(red: 0.05, green: 0.11, blue: 0.31, alpha: 1), CGColor(red: 0.08, green: 0.69, blue: 0.77, alpha: 1)])
