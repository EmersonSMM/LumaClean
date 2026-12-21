import Cocoa

func createIconImage(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        img.unlockFocus()
        return img
    }
    
    // Background: squircle with rounded corners (macOS standard 0.224 ratio)
    let margin = size * 0.05
    let iconRect = CGRect(x: margin, y: margin, width: size - margin * 2, height: size - margin * 2)
    let cornerRadius = iconRect.width * 0.224
    let path = CGPath(roundedRect: iconRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    
    // Deep lilac/violet gradient
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(calibratedRed: 0.12, green: 0.08, blue: 0.24, alpha: 1.0).cgColor, // #1E143D
        NSColor(calibratedRed: 0.35, green: 0.15, blue: 0.65, alpha: 1.0).cgColor, // #5926A6
        NSColor(calibratedRed: 0.49, green: 0.23, blue: 0.93, alpha: 1.0).cgColor  // #7C3AED
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.5, 1.0]
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    }
    
    // Subtle inner glowing border
    ctx.setStrokeColor(NSColor(calibratedRed: 0.65, green: 0.55, blue: 0.98, alpha: 0.5).cgColor)
    ctx.setLineWidth(size * 0.02)
    ctx.addPath(path)
    ctx.strokePath()
    
    ctx.restoreGState()
    
    // Glowing central emblem: Stylized LumaClean Sparkle / Diamond Star
    ctx.saveGState()
    let center = CGPoint(x: size / 2, y: size / 2)
    let emblemRadius = size * 0.28
    
    // Outer glow
    ctx.setShadow(offset: .zero, blur: size * 0.1, color: NSColor(calibratedRed: 0.75, green: 0.65, blue: 1.0, alpha: 0.9).cgColor)
    
    // 4-point star path
    let starPath = CGMutablePath()
    let innerRadius = emblemRadius * 0.25
    
    for i in 0..<8 {
        let angle = CGFloat(i) * CGFloat.pi / 4.0 - CGFloat.pi / 2.0
        let r = (i % 2 == 0) ? emblemRadius : innerRadius
        let pt = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
        if i == 0 {
            starPath.move(to: pt)
        } else {
            starPath.addLine(to: pt)
        }
    }
    starPath.closeSubpath()
    
    ctx.addPath(starPath)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    
    // Small secondary sparkles
    let s1 = CGPoint(x: center.x + emblemRadius * 0.75, y: center.y + emblemRadius * 0.65)
    let r1 = emblemRadius * 0.35
    let star2 = CGMutablePath()
    for i in 0..<8 {
        let angle = CGFloat(i) * CGFloat.pi / 4.0 - CGFloat.pi / 2.0
        let r = (i % 2 == 0) ? r1 : r1 * 0.3
        let pt = CGPoint(x: s1.x + r * cos(angle), y: s1.y + r * sin(angle))
        if i == 0 { star2.move(to: pt) } else { star2.addLine(to: pt) }
    }
    star2.closeSubpath()
    ctx.addPath(star2)
    ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.80, blue: 1.0, alpha: 0.95).cgColor)
    ctx.fillPath()
    
    ctx.restoreGState()
    img.unlockFocus()
    return img
}

let iconsetDir = "AppIcon.iconset"
try? FileManager.default.removeItem(atPath: iconsetDir)
try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(String, CGFloat)] = [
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

for (name, size) in sizes {
    let img = createIconImage(size: size)
    if let tiff = img.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: "\(iconsetDir)/\(name)"))
    }
}
print("Generated PNGs in \(iconsetDir)")
