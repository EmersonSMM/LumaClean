import Cocoa

func createMenuIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        img.unlockFocus()
        return img
    }
    
    let center = CGPoint(x: size / 2, y: size / 2)
    let emblemRadius = size * 0.40
    let innerRadius = emblemRadius * 0.28
    
    let starPath = CGMutablePath()
    for i in 0..<8 {
        let angle = CGFloat(i) * CGFloat.pi / 4.0 - CGFloat.pi / 2.0
        let r = (i % 2 == 0) ? emblemRadius : innerRadius
        let pt = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
        if i == 0 { starPath.move(to: pt) } else { starPath.addLine(to: pt) }
    }
    starPath.closeSubpath()
    
    ctx.addPath(starPath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    
    img.unlockFocus()
    img.isTemplate = true
    return img
}

let icon18 = createMenuIcon(size: 18)
if let tiff = icon18.tiffRepresentation,
   let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try? png.write(to: URL(fileURLWithPath: "MenuIcon.png"))
}

let icon36 = createMenuIcon(size: 36)
if let tiff = icon36.tiffRepresentation,
   let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try? png.write(to: URL(fileURLWithPath: "MenuIcon@2x.png"))
}
print("Generated MenuIcon template PNGs")
