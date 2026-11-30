import Cocoa

let iconsetDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "/Users/v/.gemini/antigravity/scratch/4k-lite-mac/Resources/AppIcon.iconset"

try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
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
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let s = CGFloat(pixelSize)
    let inset = s * 0.09
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225

    let cgRound = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    cg.saveGState()
    cg.addPath(cgRound)
    cg.clip()

    let colors = [
        NSColor(calibratedRed: 0.16, green: 0.84, blue: 0.48, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.04, green: 0.42, blue: 0.30, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            grad,
            start: CGPoint(x: s * 0.25, y: s * 0.92),
            end: CGPoint(x: s * 0.75, y: s * 0.08),
            options: []
        )
    }

    // Subtle inner highlight border
    cg.addPath(cgRound)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
    cg.setLineWidth(max(1.0, s * 0.02))
    cg.strokePath()

    // Bold downward arrow
    cg.setFillColor(NSColor.white.cgColor)
    let shaftW = s * 0.13
    let shaftH = s * 0.23
    let shaftRect = CGRect(x: (s - shaftW) / 2, y: s * 0.48, width: shaftW, height: shaftH)
    cg.addPath(CGPath(roundedRect: shaftRect, cornerWidth: shaftW * 0.3, cornerHeight: shaftW * 0.3, transform: nil))
    cg.fillPath()

    cg.beginPath()
    cg.move(to: CGPoint(x: s * 0.28, y: s * 0.51))
    cg.addLine(to: CGPoint(x: s * 0.72, y: s * 0.51))
    cg.addLine(to: CGPoint(x: s * 0.50, y: s * 0.30))
    cg.closePath()
    cg.fillPath()

    // "4K LITE" text
    let fontSize = s * 0.14
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .heavy),
        .foregroundColor: NSColor.white.withAlphaComponent(0.96),
        .paragraphStyle: paragraph
    ]
    let label = "4K LITE" as NSString
    label.draw(in: CGRect(x: inset, y: s * 0.13, width: rect.width, height: fontSize * 1.3), withAttributes: attrs)

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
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

for (name, px) in specs {
    if let data = renderIcon(pixelSize: px) {
        try data.write(to: URL(fileURLWithPath: "\(iconsetDir)/\(name)"))
    }
}
print("Generated crisp iconset at \(iconsetDir)")
