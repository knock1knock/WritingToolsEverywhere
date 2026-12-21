import Cocoa

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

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

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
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
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let inset = s * 0.08
    let cardRect = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let radius = cardRect.width * 0.225
    let path = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.96, green: 0.35, blue: 0.56, alpha: 1.0),
        NSColor(calibratedRed: 0.56, green: 0.33, blue: 0.95, alpha: 1.0),
        NSColor(calibratedRed: 0.19, green: 0.56, blue: 0.98, alpha: 1.0)
    ])
    gradient?.draw(in: path, angle: -45)

    // Subtle top gloss
    NSColor.white.withAlphaComponent(0.18).setStroke()
    path.lineWidth = max(1.0, s * 0.015)
    path.stroke()

    let symbolName = NSImage(systemSymbolName: "apple.intelligence", accessibilityDescription: nil) != nil
        ? "apple.intelligence"
        : "sparkles"
    if let sym = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: s * 0.44, weight: .medium)
        if let styled = sym.withSymbolConfiguration(cfg) {
            let tinted = NSImage(size: styled.size, flipped: false) { rect in
                styled.draw(in: rect)
                NSColor.white.set()
                rect.fill(using: .sourceAtop)
                return true
            }
            let targetSize = NSSize(width: s * 0.52, height: s * 0.52)
            let drawRect = NSRect(
                x: (s - targetSize.width) / 2,
                y: (s - targetSize.height) / 2,
                width: targetSize.width,
                height: targetSize.height
            )
            tinted.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        let url = URL(fileURLWithPath: iconsetPath).appendingPathComponent(name)
        try? data.write(to: url)
    }
}
