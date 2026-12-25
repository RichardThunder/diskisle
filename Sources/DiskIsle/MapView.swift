import SwiftUI
import DiskCore

struct SpaceMap: NSViewRepresentable {
    @ObservedObject var model: Session
    let node: DiskItem

    func makeNSView(context: Context) -> TileView { TileView() }
    func updateNSView(_ view: TileView, context: Context) {
        view.configure(model, node: node)
    }
}

private struct Tile {
    let rect: CGRect
    let entry: LocatedItem
    let hue: NSColor
    let depth: Int
    let index: Int
    let expanded: Bool
    let grouped: Int
    let size: Int64
}

final class TileView: NSView {
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    private weak var model: Session?
    private var node: DiskItem?
    private var focus: ItemPath = []
    private var selected: ItemPath?
    private var palette = Palette.branch
    private var metric = Metric.allocated
    private var levels = 3
    private var tiles = [Tile]()
    private var hovered: Int?
    private var tracking: NSTrackingArea?
    private var lastClick: LocatedItem?
    private var lastSize = CGSize.zero

    func configure(_ model: Session, node: DiskItem) {
        self.model = model
        let zoomed = focus != model.focus
        let changed = self.node !== node || zoomed || selected != model.selected ||
            palette != model.palette || metric != model.metric || levels != model.depth
        if changed {
            let zoomTarget = tiles.first { $0.entry.path == model.focus && $0.grouped == 0 }?.rect
            self.node = node
            focus = model.focus
            selected = model.selected
            palette = model.palette
            metric = model.metric
            levels = model.depth
            rebuild()
            if zoomed && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let anim = CABasicAnimation(keyPath: "transform")
                let point = zoomTarget.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: bounds.midX, y: bounds.midY)
                let shift = CATransform3DMakeTranslation((point.x-bounds.midX)*0.3, (point.y-bounds.midY)*0.3, 0)
                let scale = zoomTarget == nil ? 1.035 : 0.90
                anim.fromValue = NSValue(caTransform3D: CATransform3DScale(shift, scale, scale, 1))
                anim.toValue = NSValue(caTransform3D: CATransform3DIdentity)
                anim.duration = 0.18
                anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
                layer?.add(anim, forKey: "zoom")
            }
        }
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        if bounds.size != lastSize { rebuild() }
    }

    private func rebuild() {
        lastSize = bounds.size
        hovered = nil
        tiles.removeAll(keepingCapacity: true)
        if let node, bounds.width > 0, bounds.height > 0 {
            layoutChildren(node, path: focus, in: bounds, level: 1, branch: nil)
        }
        needsDisplay = true
    }

    private func layoutChildren(_ node: DiskItem, path: ItemPath, in area: CGRect, level: Int, branch: Int?) {
        let total = node.size(metric)
        guard total > 0 else { return }
        let scale = area.width * area.height / Double(total)
        var weights: [Int64] = []
        var tail = total
        for child in node.children {
            let weight = child.size(metric)
            guard weight > 0, (weights.isEmpty || Double(weight) * scale >= 115), weights.count < 450 else { break }
            weights.append(weight)
            tail -= weight
        }
        // Combine subpixel siblings. Keep their full area and expose the
        // directory listing (including zero-byte entries) on click.
        let shown = weights.count
        if tail > 0 { weights.append(tail) }
        let frames = Treemap.rectangles(weights, in: area)
        for (i, frame) in frames.enumerated() {
            let gap = min(level == 1 ? 2.0 : 1.0, min(frame.width, frame.height) * 0.12)
            let rect = frame.insetBy(dx: gap, dy: gap)
            guard rect.width >= 1, rect.height >= 1 else { continue }
            let grouped = i == shown ? node.children.count - shown : 0
            let child = grouped > 0 ? node : node.children[i]
            let childPath = grouped > 0 ? path : path + [child.name]
            let colorIndex = branch ?? i
            let hue = Swatches.tint(child, index: colorIndex, palette: palette)
            let reveal = selected?.starts(with: childPath) == true
            let expanded = grouped == 0 && child.isDirectory && (level < levels || reveal) &&
                rect.width >= 86 && rect.height >= 64 && child.size(metric) > 0
            let tile = Tile(rect: rect, entry: LocatedItem(path: childPath, item: child), hue: hue,
                            depth: level, index: i, expanded: expanded, grouped: grouped, size: weights[i])
            tiles.append(tile)
            if expanded {
                let inset = level == 1 ? 4.0 : 2.0
                let top = level == 1 ? 28.0 : 22.0
                let inner = CGRect(x: rect.minX + inset, y: rect.minY + top,
                                   width: rect.width - inset*2, height: rect.height - top - inset)
                layoutChildren(child, path: childPath, in: inner, level: level+1, branch: colorIndex)
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua,.aqua]) == .darkAqua
        var selection: Tile?
        for (i, tile) in tiles.enumerated() where tile.rect.intersects(dirtyRect) {
            drawTile(tile, dark: dark)
            if tile.grouped == 0 && tile.entry.path == selected { selection = tile }
            if i == hovered { outline(tile, color: dark ? .white : tile.hue, width: 1.8) }
        }
        if let selection { outline(selection, color: .controlAccentColor, width: 3) }
    }

    private func outline(_ tile: Tile, color: NSColor, width: CGFloat) {
        let r = tile.rect.insetBy(dx: width/2, dy: width/2)
        guard r.width > 1 && r.height > 1 else { return }
        let path = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private func drawTile(_ tile: Tile, dark: Bool) {
        let r = tile.rect
        let hue = tile.hue
        let ink = hue.blended(withFraction: dark ? 0.84 : 0.70, of: dark ? .white : .black)!
        let factor = Double((tile.index * 3 + tile.depth) % 5) * 0.055
        let mix = tile.expanded ? (tile.depth == 1 ? 0.78 : 0.68) : 0.32 + factor
        let fill = hue.blended(withFraction: dark ? 0.2 + mix*0.6 : mix, of: dark ? .black : .white)!
        let radius = min(tile.depth == 1 ? 8 : 4, min(r.width, r.height)*0.15)
        let shape = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
        fill.setFill()
        shape.fill()
        hue.withAlphaComponent(0.5).setStroke()
        shape.lineWidth = 0.65
        shape.stroke()
        if tile.grouped > 0 {
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            let stripes = NSBezierPath()
            for x in stride(from: r.minX - r.height, to: r.maxX, by: 6) {
                stripes.move(to: CGPoint(x: x, y: r.maxY))
                stripes.line(to: CGPoint(x: x+r.height, y: r.minY))
            }
            ink.withAlphaComponent(0.09).setStroke()
            stripes.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        let node = tile.entry.item
        if tile.grouped == 0, let tag = model?.tags[tile.entry.path], min(r.width,r.height) >= 9 {
            NSColor(tag.color).setFill()
            NSBezierPath(ovalIn: CGRect(x: r.maxX-10, y: r.minY+3, width: 7, height: 7)).fill()
        }
        guard r.width >= 39, r.height >= 16 else { return }
        let name = tile.grouped > 0 ? (r.width >= 92 ? "其余 \(tile.grouped) 项" : "+\(tile.grouped)") : node.name
        let size = bytes(tile.size)
        let secondary = ink.withAlphaComponent(0.78)
        if tile.expanded {
            let h = tile.depth == 1 ? 28.0 : 22.0
            let f = tile.depth == 1 ? 13.0 : 11.0
            let top = r.minY + (h-f-3)/2
            let right = r.width >= 155 ? 77.0 : 6.0
            glyph("folder.fill", x: r.minX+8, y: r.minY + h/2, size: f, color: secondary)
            label(name, x: r.minX+f+13, y: top, width: r.width-right-f-13, size: f, ink: ink, weight: .semibold)
            if right > 6 {
                label(size, x: r.maxX-right, y: top+1, width: right-14, size: f-1, ink: secondary, align: .right)
            }
        } else {
            let large = r.width >= 140 && r.height >= 92
            let sizeFont = large ? 13.0 : 10.5
            let f = large ? 15.0 : (r.width >= 85 ? 12 : 10.5)
            let two = r.height >= 36 && r.width >= 53
            let top = r.midY - (two ? f+4 : (f+3)/2) + (large ? 15 : 0)
            if large {
                glyph(tile.grouped > 0 ? "square.grid.3x3.fill" : FileKind.kind(of: node).symbol,
                      x: r.midX - 11, y: top - 19, size: 22, color: secondary)
            }
            label(name, x: r.minX+5, y: top, width: r.width-10, size: f,
                  ink: ink, weight: .semibold, align: .center)
            if two {
                label(size, x: r.minX+3, y: top+f+5, width: r.width-6, size: sizeFont, ink: secondary, align: .center)
            }
        }
    }

    private func label(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat, size: CGFloat,
                       ink: NSColor, weight: NSFont.Weight = .medium, align: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byTruncatingMiddle
        (text as NSString).draw(in: CGRect(x: x, y: y, width: width, height: size+4),
            withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                             .foregroundColor: ink, .paragraphStyle: style])
    }

    private func glyph(_ name: String, x: CGFloat, y: CGFloat, size: CGFloat, color: NSColor) {
        let config = NSImage.SymbolConfiguration(paletteColors: [color])
        guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }
        let ratio = size/max(icon.size.width,icon.size.height)
        let w = icon.size.width*ratio, h = icon.size.height*ratio
        icon.draw(in: CGRect(x: x+(size-w)/2, y: y-h/2, width: w, height: h),
                  from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved,.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    private func hit(_ event: NSEvent) -> Int? {
        let point = convert(event.locationInWindow, from: nil)
        return tiles.lastIndex(where: { $0.rect.contains(point) })
    }

    private func highlight(_ index: Int?) {
        guard hovered != index else { return }
        if let hovered { setNeedsDisplay(tiles[hovered].rect.insetBy(dx: -2, dy: -2)) }
        hovered = index
        if let index {
            let tile = tiles[index]
            setNeedsDisplay(tile.rect.insetBy(dx: -2, dy: -2))
            toolTip = tile.grouped == 0
                ? "\(tile.entry.item.name)  ·  \(bytes(tile.size))\n双击\(tile.entry.item.isDirectory ? "进入文件夹" : "在访达中显示")"
                : "其余 \(tile.grouped) 项  ·  \(bytes(tile.size))\n单击查看列表"
        } else { toolTip = nil }
        model?.hover.item = index.map { tiles[$0].entry }
    }

    override func mouseEntered(with event: NSEvent) { highlight(hit(event)) }
    override func mouseMoved(with event: NSEvent) { highlight(hit(event)) }
    override func mouseExited(with event: NSEvent) {
        highlight(nil)
        model?.hover.item = nil
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard let model else { return }
        // Click one may have expanded the tile, moving a child under the cursor.
        if event.clickCount == 2, let lastClick {
            if lastClick.item.isDirectory { model.zoom(lastClick.path) }
            else { model.reveal(lastClick.path) }
            return
        }
        lastClick = nil
        guard let i = hit(event) else { model.select(nil); return }
        let tile = tiles[i]
        if tile.grouped > 0 {
            model.zoom(tile.entry.path)
            model.listMode = true
        } else {
            lastClick = tile.entry
            model.select(tile.entry.path)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let i = hit(event), let model else { return nil }
        let entry = tiles[i].entry
        let menu = NSMenu()
        func add(_ title: String, _ symbol: String, _ action: @escaping () -> Void) {
            let item = ActionItem(title: title, action: #selector(ActionItem.performAction), keyEquivalent: "")
            item.block = action
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.target = item
            menu.addItem(item)
        }
        if entry.item.isDirectory {
            add("进入文件夹", "arrow.down.right.and.arrow.up.left") { model.zoom(entry.path) }
        }
        add("在访达中显示", "magnifyingglass") { model.reveal(entry.path) }
        add("复制路径", "doc.on.doc") { model.copyPath(entry.path) }
        menu.addItem(.separator())
        for tag in Tag.allCases {
            add(tag.title + "标记", "circle.fill") { model.tag(entry.path, tag) }
            menu.items.last?.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [NSColor(tag.color)]))
            menu.items.last?.state = model.tags[entry.path] == tag ? .on : .off
        }
        return menu
    }
    override func keyDown(with event: NSEvent) {
        guard let model else { return }
        if let n = Int(event.charactersIgnoringModifiers ?? ""), (0...4).contains(n),
           let path = model.hover.item?.path ?? model.selected {
            model.tag(path, n == 0 ? nil : Tag.allCases[n-1])
        } else if event.keyCode == 51 {
            if event.modifierFlags.contains(.shift) { model.forward() } else { model.back() }
        } else if event.keyCode == 36, let entry = model.selection {
            if entry.item.isDirectory { model.zoom(entry.path) } else { model.reveal(entry.path) }
        } else if event.keyCode == 53 { model.select(nil) }
        else { super.keyDown(with: event) }
    }
}

private final class ActionItem: NSMenuItem {
    var block: (() -> Void)?
    @objc func performAction() { block?() }
}
