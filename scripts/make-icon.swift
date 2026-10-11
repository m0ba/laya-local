import AppKit
import CoreGraphics
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let resources = root.appendingPathComponent("Resources", isDirectory: true)
let iconset = root.appendingPathComponent("build/AppIcon.iconset", isDirectory: true)
let icns = resources.appendingPathComponent("AppIcon.icns")

try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)

func symbolImage(name: String, pointSize: CGFloat, color: NSColor) -> CGImage? {
    guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil) else {
        return nil
    }
    let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
    let configured = symbol.withSymbolConfiguration(configuration) ?? symbol
    var rect = CGRect(origin: .zero, size: configured.size)
    return configured.cgImage(forProposedRect: &rect, context: nil, hints: nil)
}

func render(size: Int) throws -> Data {
    let side = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "LayaLocalIcon", code: 1)
    }

    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)

    let inset = side * 0.035
    let rect = CGRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
    let radius = side * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    context.saveGState()
    context.addPath(path)
    context.clip()
    let colors = [
        NSColor(calibratedRed: 0.42, green: 0.66, blue: 1.0, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.12, green: 0.34, blue: 0.94, alpha: 1).cgColor,
    ] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1])!
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: side * 0.15, y: side * 0.95),
        end: CGPoint(x: side * 0.85, y: side * 0.05),
        options: []
    )
    context.restoreGState()

    context.addPath(path)
    context.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
    context.setLineWidth(max(1, side * 0.006))
    context.strokePath()

    context.saveGState()
    context.addPath(path)
    context.clip()

    if let brain = symbolImage(name: "brain.head.profile", pointSize: side * 0.42, color: .white) {
        let drawSide = side * 0.672
        let drawRect = CGRect(
            x: (side - drawSide) / 2,
            y: (side - drawSide) / 2 - side * 0.005,
            width: drawSide,
            height: drawSide
        )
        context.draw(brain, in: drawRect)
    }
    context.restoreGState()

    guard
        let cgImage = context.makeImage(),
        let representation = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "LayaLocalIcon", code: 2)
    }
    return representation
}

let outputs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, size) in outputs {
    try render(size: size).write(to: iconset.appendingPathComponent(name))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    throw NSError(domain: "LayaLocalIcon", code: Int(process.terminationStatus))
}

print("Icon: \(icns.path)")
