import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
let outputPath = args.count > 1 ? args[1] : "Resources/AppIcon.icns"
let outputURL = URL(fileURLWithPath: outputPath)
let outputDir = outputURL.deletingLastPathComponent()

let fileManager = FileManager.default
try fileManager.createDirectory(at: outputDir, withIntermediateDirectories: true)

let tempIconset = fileManager.temporaryDirectory.appendingPathComponent("MacKeyRoll-\(UUID().uuidString).iconset")
try fileManager.createDirectory(at: tempIconset, withIntermediateDirectories: true)
defer { try? fileManager.removeItem(at: tempIconset) }

func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fatalError("Failed to allocate bitmap representation")
    }

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        fatalError("Failed to create graphics context")
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let scale = size / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    // macOS standard icon inset (~100px margin around 824px squircle).
    let cardRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 186
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow around outer squircle.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: NSColor.black.withAlphaComponent(0.38).cgColor)
    ctx.addPath(cardPath)
    ctx.setFillColor(NSColor(srgbRed: 0.08, green: 0.095, blue: 0.125, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip all interior drawing inside the squircle.
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    // Background obsidian gradient.
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(srgbRed: 0.07, green: 0.09, blue: 0.12, alpha: 1.0).cgColor,
        NSColor(srgbRed: 0.11, green: 0.14, blue: 0.19, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: 512, y: 100),
            end: CGPoint(x: 512, y: 924),
            options: []
        )
    }

    // Piano Roll rows (7 stylized horizontal lanes across the right grid area).
    let stripMaxX: CGFloat = 310
    let gridMinX = stripMaxX
    let gridWidth = cardRect.maxX - gridMinX
    let laneCount = 7
    let laneHeight = cardRect.height / CGFloat(laneCount)

    // 0 = bottom (Root C), 1 = D (in), 2 = D# (in minor), 3 = E (out), 4 = F (in), 5 = G (in), 6 = G# (out)
    let laneStyles: [(isBlack: Bool, isInKey: Bool, isRoot: Bool)] = [
        (false, true, true),   // Root lane (Amber highlight)
        (true, false, false),  // Out-of-key black
        (false, true, false),  // In-key cyan
        (true, true, false),   // In-key cyan
        (false, false, false), // Out-of-key
        (false, true, false),  // In-key cyan
        (true, false, false)   // Out-of-key black
    ]

    for index in 0..<laneCount {
        let y = cardRect.minY + CGFloat(index) * laneHeight
        let info = laneStyles[index]
        let laneRect = CGRect(x: gridMinX, y: y, width: gridWidth, height: laneHeight)

        // Base Logic-style row tone.
        let baseTone: NSColor = info.isBlack
            ? NSColor(srgbRed: 0.10, green: 0.115, blue: 0.145, alpha: 1.0)
            : NSColor(srgbRed: 0.145, green: 0.165, blue: 0.205, alpha: 1.0)
        ctx.setFillColor(baseTone.cgColor)
        ctx.fill(laneRect)

        // Highlight overlay tint.
        if info.isRoot {
            let rootColors = [
                NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 0.48).cgColor,
                NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 0.22).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: colorSpace, colors: rootColors, locations: [0.0, 1.0]) {
                ctx.saveGState()
                ctx.clip(to: laneRect)
                ctx.drawLinearGradient(grad, start: CGPoint(x: gridMinX, y: y), end: CGPoint(x: cardRect.maxX, y: y), options: [])
                ctx.restoreGState()
            }
            // Crisp amber left-edge tonic bar.
            ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.67, blue: 0.14, alpha: 0.98).cgColor)
            ctx.fill(CGRect(x: gridMinX, y: y, width: 16, height: laneHeight))
        } else if info.isInKey {
            let cyanColors = [
                NSColor(srgbRed: 0.0, green: 0.78, blue: 0.92, alpha: 0.36).cgColor,
                NSColor(srgbRed: 0.0, green: 0.72, blue: 0.88, alpha: 0.14).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: colorSpace, colors: cyanColors, locations: [0.0, 1.0]) {
                ctx.saveGState()
                ctx.clip(to: laneRect)
                ctx.drawLinearGradient(grad, start: CGPoint(x: gridMinX, y: y), end: CGPoint(x: cardRect.maxX, y: y), options: [])
                ctx.restoreGState()
            }
        }

        // Horizontal lane divider.
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.08).cgColor)
        ctx.fill(CGRect(x: gridMinX, y: y, width: gridWidth, height: 2))

        // Left piano key strip.
        let keyRect = CGRect(x: cardRect.minX, y: y, width: stripMaxX - cardRect.minX, height: laneHeight)
        let keyColor: NSColor = info.isBlack
            ? NSColor(srgbRed: 0.10, green: 0.11, blue: 0.14, alpha: 1.0)
            : NSColor(srgbRed: 0.91, green: 0.93, blue: 0.96, alpha: 1.0)
        ctx.setFillColor(keyColor.cgColor)
        ctx.fill(keyRect)

        // Subtle key divider.
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.22).cgColor)
        ctx.fill(CGRect(x: cardRect.minX, y: y, width: stripMaxX - cardRect.minX, height: 3))

        // Scale indicator dot on the right side of the piano key.
        if info.isInKey {
            let dotSize: CGFloat = info.isRoot ? 34 : 26
            let dotRect = CGRect(
                x: stripMaxX - dotSize - 24,
                y: y + (laneHeight - dotSize) * 0.5,
                width: dotSize,
                height: dotSize
            )
            let dotColor = info.isRoot
                ? NSColor(srgbRed: 1.0, green: 0.65, blue: 0.08, alpha: 1.0)
                : NSColor(srgbRed: 0.0, green: 0.78, blue: 0.92, alpha: 1.0)
            ctx.setFillColor(dotColor.cgColor)
            ctx.fillEllipse(in: dotRect)
        }
    }

    // Subtle vertical beat lines across the grid.
    for beat in 1..<3 {
        let bx = gridMinX + gridWidth * CGFloat(beat) / 3.0
        ctx.setFillColor(NSColor.white.withAlphaComponent(beat == 1 ? 0.12 : 0.08).cgColor)
        ctx.fill(CGRect(x: bx, y: cardRect.minY, width: 2.5, height: cardRect.height))
    }

    // Three untinted Logic-green MIDI note pills demonstrating note preservation.
    let noteSpecs: [(lane: Int, x: CGFloat, w: CGFloat)] = [
        (0, 360, 290),
        (2, 485, 250),
        (5, 610, 230)
    ]
    for spec in noteSpecs {
        let ny = cardRect.minY + CGFloat(spec.lane) * laneHeight + 24
        let nh = laneHeight - 48
        let noteRect = CGRect(x: spec.x, y: ny, width: spec.w, height: nh)
        let notePath = CGPath(roundedRect: noteRect, cornerWidth: 18, cornerHeight: 18, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.addPath(notePath)
        ctx.setFillColor(NSColor(srgbRed: 0.21, green: 0.78, blue: 0.45, alpha: 1.0).cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.addPath(notePath)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(3)
        ctx.strokePath()
    }

    // Subtle divider between keyboard strip and grid.
    ctx.setFillColor(NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.fill(CGRect(x: stripMaxX - 2, y: cardRect.minY, width: 4, height: cardRect.height))

    // Top specular glass rim inside squircle.
    ctx.restoreGState()
    ctx.addPath(cardPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
    ctx.setLineWidth(6)
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    return png
}

let iconSpecs: [(filename: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for spec in iconSpecs {
    let data = renderIcon(pixelSize: spec.pixels)
    try data.write(to: tempIconset.appendingPathComponent(spec.filename))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", tempIconset.path, "-o", outputURL.path]
try process.run()
process.waitUntilExit()

guard process.terminationStatus == 0 else {
    fputs("iconutil failed with exit code \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

print("Generated icon: \(outputURL.path)")
