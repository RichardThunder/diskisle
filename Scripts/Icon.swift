import AppKit

func paint(_ size: Int, to url: URL) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let scale = CGFloat(size)/1024
    context.cgContext.scaleBy(x: scale, y: scale)
    func color(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16)/255, green: CGFloat((hex >> 8)&255)/255,
                blue: CGFloat(hex & 255)/255, alpha: 1)
    }
    func block(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ top: Int, _ bottom: Int) {
        let rect = NSRect(x: x, y: y, width: w, height: h)
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.shadowBlurRadius = 14
        shadow.shadowOffset = NSSize(width: 0, height: -10)
        shadow.set()
        color(bottom).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: color(top), ending: color(bottom))!.draw(in: path, angle: -90)
        NSColor.white.withAlphaComponent(0.25).setStroke()
        path.lineWidth = 5
        path.stroke()
    }
    block(95,95,834,834,191,0x4599FF,0x123EC7)
    block(190,448,306,384,47,0xFFFFFF,0xCCE8FF)
    block(528,612,306,220,47,0x9DFFE8,0x42DFBB)
    block(528,448,306,132,40,0xFFE8A6,0xFFAE51)
    block(190,192,185,224,43,0xB1E2FF,0x5ABEFF)
    block(407,192,427,224,43,0xE8F8FF,0x8DBAFF)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.4)
    shadow.shadowBlurRadius = 20
    shadow.shadowOffset = .init(width: 0,height: -10)
    shadow.set()
    let lens = NSBezierPath(ovalIn: NSRect(x: 388,y: 325,width: 322,height: 322))
    color(0x17419E).withAlphaComponent(0.68).setFill()
    lens.fill()
    NSColor.white.setStroke()
    lens.lineWidth = 59
    lens.stroke()
    let handle = NSBezierPath()
    handle.move(to: NSPoint(x: 683,y: 352))
    handle.line(to: NSPoint(x: 812,y: 223))
    handle.lineWidth = 80
    handle.lineCapStyle = .round
    handle.stroke()
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for side in [16,32,128,256,512] {
    for density in [1,2] {
        let name = "icon_\(side)x\(side)" + (density == 1 ? "" : "@2x") + ".png"
        try paint(side*density, to: folder.appendingPathComponent(name))
    }
}
