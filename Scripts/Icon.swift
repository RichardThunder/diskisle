import AppKit

// Design space is 1024 points, with the origin at the lower left.
typealias Shape = NSBezierPath

func color(_ hex: Int, _ opacity: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: opacity)
}

func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Shape {
    Shape(ovalIn: NSRect(x: x-rx, y: y-ry, width: 2*rx, height: 2*ry))
}

func path(_ x: CGFloat, _ y: CGFloat, _ draw: (Shape) -> Void) -> Shape {
    let p = Shape()
    p.move(to: NSPoint(x: x, y: y))
    draw(p)
    return p
}

extension NSBezierPath {
    func line(_ x: CGFloat, _ y: CGFloat) { line(to: NSPoint(x: x, y: y)) }
    func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        curve(to: NSPoint(x: x, y: y), controlPoint1: NSPoint(x: a, y: b), controlPoint2: NSPoint(x: c, y: d))
    }
    func paint(_ colors: [Int], angle: CGFloat = -90) {
        NSGradient(colors: colors.map { color($0) })!.draw(in: self, angle: angle)
    }
    func edge(_ hex: Int, _ width: CGFloat, _ alpha: CGFloat = 1) {
        color(hex, alpha).setStroke()
        lineWidth = width
        lineCapStyle = .round
        lineJoinStyle = .round
        stroke()
    }
    func drop(_ hex: Int, _ opacity: CGFloat, _ blur: CGFloat, _ y: CGFloat = 0) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = color(hex, opacity)
        let scale = NSGraphicsContext.current!.cgContext.ctm.a
        shadow.shadowBlurRadius = blur * scale
        shadow.shadowOffset = CGSize(width: 0, height: y * scale)
        shadow.set()
        color(hex).setFill()
        fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}

func drawIcon(size: Int) {
    let small = size <= 32
    let base = path(512, 928) { p in
        p.line(667, 928)
        p.curve(862, 928, 928, 862, 928, 667)
        p.line(928, 357)
        p.curve(928, 162, 862, 96, 667, 96)
        p.line(357, 96)
        p.curve(162, 96, 96, 162, 96, 357)
        p.line(96, 667)
        p.curve(96, 862, 162, 928, 357, 928)
        p.close()
    }
    base.drop(0x071738, 0.32, 18, -12)
    base.paint([0x1850C3, 0x37BFFC, 0x88F0FA, 0x235CDD, 0x09165C])
    base.edge(0xFFFFFF, 5, 0.24)
    base.addClip()
    let sun = oval(379, 647, small ? 141 : 123, small ? 141 : 123)
    sun.drop(0xFFE8A1, 0.75, 58)
    sun.paint([0xFFFAC5, 0xFFCE57, 0xFF823A])
    if !small {
        sun.edge(0xFFFFDC, 4, 0.65)
        for (x,y,w): (CGFloat,CGFloat,CGFloat) in [(651,768,79),(752,709,51)] {
            path(x,y) { p in
                p.curve(x+w*0.2,y+2,x+w*0.4,y-6,x+w*0.5,y-18)
                p.curve(x+w*0.6,y-4,x+w*0.8,y+9,x+w,y+11)
            }.edge(0xFFFFFF, 9, 0.96)
        }
    }

    // A machined disk edge under the water. The lower bevel stays visible
    // at Finder's smallest size, where the fine concentric grooves disappear.
    let disk = path(161, 435) { p in
        p.line(161, 370)
        p.curve(161, 271, 318, 191, 512, 191)
        p.curve(706, 191, 863, 271, 863, 370)
        p.line(863, 435)
        p.close()
    }
    disk.drop(0x000D52, 0.75, 34, -21)
    disk.paint([0x6583BB,0xE8F9FF,0x95B5E5,0xFCFFFF,0x93B4E2,0x5069A4,0xCBEDFF], angle: 0)
    disk.edge(0xBBDFFF, 4, 0.7)
    let water = oval(512, 435, 351, 178)
    water.paint([0xD1FFFC,0x37F4E8,0x00A8EA,0x194AD5])
    water.edge(0xE1FFFF, small ? 20 : 11)
    if !small {
        oval(512, 435, 321, 150).edge(0xD4FFFF, 4, 0.56)
        oval(512, 435, 274, 117).edge(0xF4FFFF, 6, 0.85)
        path(631, 241) { $0.curve(651, 245, 670, 249, 688, 255) }.edge(0x23448C, 18)
        path(632, 243) { $0.curve(651, 247, 670, 251, 687, 257) }.edge(0x62FFF4, 9)
    }

    // Warm shore, a folded green ridge, then a bright wave across its foot.
    let shore = oval(509, 451, 257, 84)
    shore.drop(0x06468B, 0.55, 17, -9)
    shore.paint([0xFFB650,0xFFF5B4])
    shore.edge(0xF5FFF8, small ? 13 : 7)
    let ridge = path(263, 467) { p in
        p.curve(324, 505, 352, 601, 401, 579)
        p.line(438, 560)
        p.curve(481, 601, 526, 712, 565, 709)
        p.curve(613, 707, 646, 573, 759, 463)
        p.curve(699, 397, 344, 389, 263, 467)
        p.close()
    }
    ridge.paint([0xC9FF8B,0x51EB8C,0x03B981,0x007C79], angle: -60)
    NSGraphicsContext.saveGraphicsState()
    ridge.addClip()
    path(566, 725) { p in
        p.curve(535, 637, 638, 594, 503, 403)
        p.line(802,391); p.line(802,725); p.close()
    }.paint([0x22BE9A,0x006D77,0x003B62], angle: -37)
    path(388, 589) { p in
        p.curve(427, 560, 391, 503, 483, 492)
        p.curve(519, 487, 544, 453, 554, 383)
        p.line(654,382); p.line(437,566); p.close()
    }.paint([0x00B58F,0x005055])
    if !small {
        path(547, 705) { p in
            p.curve(482, 644, 463, 544, 402, 513)
            p.curve(471, 530, 524, 639, 547, 705)
        }.paint([0xFAFFC5,0x9AF178])
        path(574,702) { p in
            p.curve(594,630, 609,581, 676,530)
            p.line(670,635); p.close()
        }.paint([0x66EEB2,0x039B8E])
    }
    NSGraphicsContext.restoreGraphicsState()
    let wave = path(298, 390) { p in
        p.curve(464, 298, 620, 505, 810, 406)
        p.curve(636, 454, 473, 245, 298, 390)
    }
    wave.paint([0xFFFFFF,0x9BFDFE,0x33D7FC])
    if !small {
        path(491,338) { p in p.curve(607,355,686,438,767,397) }.edge(0xEEFFFF, 6, 0.83)
    }
}

func paint(_ size: Int, to url: URL) throws {
    // Supersample tiny icons to keep diagonal ridges smooth at 1×.
    let pixels = max(size, 256)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let scale = CGFloat(pixels) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)
    drawIcon(size: size)
    var output = bitmap
    if pixels != size {
        output = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let target = NSGraphicsContext(bitmapImageRep: output)!.cgContext
        target.interpolationQuality = .high
        target.draw(bitmap.cgImage!, in: CGRect(x: 0, y: 0, width: size, height: size))
    }
    try output.representation(using: .png, properties: [:])!.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for side in [16,32,128,256,512] {
    for density in [1,2] {
        let name = "icon_\(side)x\(side)" + (density == 1 ? "" : "@2x") + ".png"
        try paint(side*density, to: folder.appendingPathComponent(name))
    }
}
