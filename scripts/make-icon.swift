// Renders Ratio Windows' app icon and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift   (or: make icon)
//
// The picture: an ultrawide screen with a 16:9 window filling its height on
// the left and notes on the right, which is exactly what the app is for.
import AppKit
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

func render(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let cg = NSGraphicsContext.current!.cgContext
    cg.scaleBy(x: s / 1024, y: s / 1024)

    // macOS icon grid: 824×824 body centered on a 1024 canvas, with a soft shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
    cg.addPath(shape)
    cg.setFillColor(CGColor(gray: 0, alpha: 1))
    cg.fillPath()
    cg.restoreGState()

    // Deep blue to teal, top-left to bottom-right.
    cg.saveGState()
    cg.addPath(shape)
    cg.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [srgb(18, 92, 140), srgb(34, 189, 158)] as CFArray,
                              locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 100, y: 924), end: CGPoint(x: 924, y: 100), options: [])
    let shine = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [CGColor(gray: 1, alpha: 0.16), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(shine, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 560), options: [])
    cg.restoreGState()

    // The ultrawide screen.
    let screen = CGRect(x: 170, y: 340, width: 684, height: 344)
    cg.setStrokeColor(CGColor(gray: 1, alpha: 0.95))
    cg.setLineWidth(24)
    cg.addPath(CGPath(roundedRect: screen, cornerWidth: 34, cornerHeight: 34, transform: nil))
    cg.strokePath()

    // The 16:9 window, full height, on the left.
    let inset: CGFloat = 40
    let windowHeight = screen.height - inset * 2
    let window = CGRect(x: screen.minX + inset, y: screen.minY + inset,
                        width: (windowHeight * 16 / 9).rounded(), height: windowHeight)
    cg.setFillColor(CGColor(gray: 1, alpha: 1))
    cg.addPath(CGPath(roundedRect: window, cornerWidth: 22, cornerHeight: 22, transform: nil))
    cg.fillPath()

    // Traffic lights.
    for (i, color) in [srgb(255, 95, 87), srgb(254, 188, 46), srgb(40, 200, 64)].enumerated() {
        let cx = window.minX + 30 + CGFloat(i) * 34
        let cy = window.maxY - 28
        cg.setFillColor(color)
        cg.fillEllipse(in: CGRect(x: cx - 11, y: cy - 11, width: 22, height: 22))
    }

    // Notes on the right.
    let notesX = window.maxX + 38
    let notesWidth = screen.maxX - inset - notesX
    cg.setFillColor(CGColor(gray: 1, alpha: 0.6))
    for (j, fraction) in [1.0, 0.75, 1.0, 0.55, 0.85].enumerated() {
        let y = window.maxY - 48 - CGFloat(j) * 48
        let line = CGRect(x: notesX, y: y, width: notesWidth * CGFloat(fraction), height: 18)
        cg.addPath(CGPath(roundedRect: line, cornerWidth: 9, cornerHeight: 9, transform: nil))
        cg.fillPath()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try render(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}

let output = root.appendingPathComponent("Resources/AppIcon.icns")
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try process.run()
process.waitUntilExit()
print(process.terminationStatus == 0 ? "✓ \(output.path)" : "iconutil failed")
