import SwiftUI
import DiskCore

func bytes(_ value: Int64) -> String {
    var n = Double(value)
    let units = ["B","KB","MB","GB","TB","PB","EB"]
    var i = 0
    while n >= 1000 && i < units.count - 1 { n /= 1000; i += 1 }
    let places = n == n.rounded() || n >= 100 ? 0 : (n >= 10 ? 1 : 2)
    return String(format: "%.*f %@", places, n, units[i])
}

func fraction(_ amount: Int64, _ total: Int64) -> Double {
    total > 0 ? min(1, Double(amount) / Double(total)) : 0
}

func percent(_ ratio: Double) -> String {
    ratio > 0 && ratio < 0.001 ? "<0.1%" : String(format: "%.1f%%", ratio * 100)
}

extension Tag {
    var color: Color {
        switch self {
        case .red: return .red
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        }
    }
}

extension FileKind {
    var symbol: String {
        ["folder.fill","film.fill","music.note","photo.fill","doc.zipper",
         "doc.text.fill","chevron.left.forwardslash.chevron.right","doc.fill"][rawValue]
    }
    var title: String { ["文件夹","视频","音频","图片","压缩包与镜像","文档","代码","其他"][rawValue] }
}

extension NSColor {
    convenience init(hex: Int) {
        self.init(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

enum Swatches {
    static let hues = [0x408AF2, 0x29B4A0, 0x9870EB, 0xF39B43, 0xEA698D, 0x3DAACC, 0x81B350, 0x6877EE].map(NSColor.init(hex:))
    static func kindColor(_ kind: FileKind) -> NSColor {
        hues[[0, 2, 4, 1, 3, 5, 6, 7][kind.rawValue]]
    }
    static func tint(_ item: DiskItem, index: Int, palette: Palette) -> NSColor {
        switch palette {
        case .branch: return hues[index % hues.count]
        case .kind: return kindColor(FileKind.kind(of: item))
        case .classic: return item.isDirectory ? NSColor(hex: 0xDB9D59) : hues[0]
        }
    }
}

struct Bar: View {
    let value: Double
    var color: Color = .accentColor
    var body: some View {
        GeometryReader { geo in
            Capsule().fill(.primary.opacity(0.09)).overlay(alignment: .leading) {
                Capsule().fill(color).frame(width: geo.size.width * value)
            }
        }.frame(height: 5)
    }
}

struct ToolButton: View {
    var symbol: String
    var hint: String
    var active = false
    var action: () -> Void
    @State private var hovered = false
    @Environment(\.isEnabled) private var enabled
    init(_ symbol: String, _ hint: String, active: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol; self.hint = hint; self.active = active; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .medium))
                .foregroundStyle(active ? Color.accentColor : .primary)
                .frame(width: 30, height: 29)
                .background((hovered && enabled ? Color.primary.opacity(0.08) : .clear), in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(hint).accessibilityLabel(hint)
            .onHover { hovered = $0 }
    }
}
