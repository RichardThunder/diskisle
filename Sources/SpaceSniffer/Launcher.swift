import SwiftUI
import DiskCore

struct Volume: Identifiable {
    let id: URL
    let name: String
    let total: Int64
    let free: Int64
    let icon: NSImage

    init(_ url: URL) {
        id = url
        let attrs = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey])
        name = attrs?.volumeName ?? url.lastPathComponent
        total = Int64(attrs?.volumeTotalCapacity ?? 0)
        free = Int64(attrs?.volumeAvailableCapacity ?? 0)
        icon = NSWorkspace.shared.icon(forFile: url.path)
    }

    static func mounted() -> [Volume] {
        let root = URL(fileURLWithPath: "/", isDirectory: true)
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil,
                                                        options: [.skipHiddenVolumes]) ?? []
        return ([root] + urls.filter { $0.path.hasPrefix("/Volumes/") }).map(Volume.init)
    }
}

struct Launcher: View {
    @ObservedObject var model: Session
    @State private var disks = Volume.mounted()
    private let home = FileManager.default.homeDirectoryForCurrentUser

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.accentColor.opacity(0.055), Color.clear], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 17) {
                        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 90,height: 90)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("SpaceSniffer").font(.system(size: 32, weight: .bold, design: .rounded))
                            Text("选择一个位置，查看哪些文件占用了磁盘空间。")
                                .font(.system(size: 14)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        ToolButton("questionmark.circle", "使用指南") { model.help = true }
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        Text("磁盘").font(.headline)
                        VStack(spacing: 0) {
                            ForEach(disks) { disk in
                                if disk.id != disks.first?.id { Divider().padding(.horizontal, 16) }
                                HStack(spacing: 18) {
                                    Image(nsImage: disk.icon).resizable().frame(width: 54,height: 54)
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(disk.name).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                                        if disk.total > 0 {
                                            Bar(value: fraction(disk.total-disk.free, disk.total))
                                            HStack {
                                                Text("已用 " + bytes(max(0,disk.total-disk.free)))
                                                Spacer()
                                                Text("可用 \(bytes(disk.free)) / 共 \(bytes(disk.total))")
                                            }.font(.system(size: 12)).foregroundStyle(.secondary)
                                        }
                                    }
                                    Button("扫描磁盘") { model.scan(disk.id) }
                                        .controlSize(.large).buttonStyle(.borderedProminent).padding(.leading, 15)
                                }.padding(20)
                            }
                        }.panel()
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        Text("常用位置").font(.headline)
                        HStack(spacing: 12) {
                            shortcut("个人文件夹", "house.fill", home, .blue)
                            shortcut("下载", "arrow.down.circle.fill", home.appendingPathComponent("Downloads"), .teal)
                            shortcut("桌面", "desktopcomputer", home.appendingPathComponent("Desktop"), .purple)
                            shortcut("应用程序", "square.grid.2x2.fill", URL(fileURLWithPath: "/Applications"), .orange)
                        }
                    }
                    HStack(spacing: 14) {
                        Image(systemName: "folder.badge.plus").font(.system(size: 26)).foregroundStyle(Color.accentColor)
                        Text("拖入文件夹，或从访达中选择").foregroundStyle(.secondary)
                        Spacer()
                        Button("选择文件夹…") { model.choose() }.controlSize(.large)
                    }.padding(.horizontal, 24).frame(height: 82)
                        .background(Color.accentColor.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
                        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.accentColor.opacity(0.45),
                            style: StrokeStyle(lineWidth: 1.3, dash: [5,4])) }
                    Label("仅读取文件信息，所有分析均在本机完成", systemImage: "lock.shield")
                        .font(.system(size: 12)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }.frame(maxWidth: 600).frame(maxWidth: .infinity).padding(.horizontal, 40).padding(.vertical, 24)
                    .containerRelativeFrame(.vertical) { height, _ in
                        max(height, 490 + CGFloat(disks.count) * 115)
                    }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in disks = Volume.mounted() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in disks = Volume.mounted() }
    }
    private func shortcut(_ name: String, _ symbol: String, _ url: URL, _ color: Color) -> some View {
        Button { model.scan(url) } label: {
            VStack(spacing: 9) {
                Image(systemName: symbol).font(.system(size: 24, weight: .medium)).foregroundStyle(color).frame(height: 28)
                Text(name).font(.system(size: 13, weight: .medium))
            }.frame(maxWidth: .infinity).frame(height: 91).panel().contentShape(Rectangle())
        }.buttonStyle(.plain).help("扫描 \(url.path)")
    }
}

private extension View {
    func panel() -> some View {
        background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Color.primary.opacity(0.09)) }
            .shadow(color: .black.opacity(0.035), radius: 5, y: 2)
    }
}

struct Guide: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("使用 SpaceSniffer").font(.title2.bold())
            Text("矩形越大，占用越多。单击文件夹展开一层，双击进入。右键在访达中定位或添加临时标记。斜纹区域合并了较小的项目，单击可查看列表。")
            Divider()
            Text("组合筛选").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 25, verticalSpacing: 10) {
                example("*.jpg;*.heic", "显示两种扩展名的图片")
                example("*.mov;>1gb", "大于 1 GB 的 MOV 文件")
                example(">6months;|*.zip", "半年未修改，排除 ZIP 文件")
                example("\\Downloads;>100mb", "Downloads 下超过 100 MB 的文件")
                example(":red 或 |:all", "红色标记或所有未标记的文件")
            }
            Text("用分号分隔条件。名称支持部分匹配、* 和 ?。大小按当前统计方式计算。标记只在当前扫描会话内有效。").foregroundStyle(.secondary)
            Divider()
            Text("快捷键").font(.headline)
            Text("⌘O  选取文件夹　 ⌘F  筛选　 ⌘R  重新扫描或停止\n⌘[ / ⌘]  后退与前进　 ⌘↑  上一级　 ⌘− / ⌘+  调整层级\n选中图块后按 1–4 标记颜色，按 0 取消标记。").lineSpacing(5)
            HStack { Spacer(); Button("完成") { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(26).frame(width: 500).fixedSize(horizontal: false, vertical: true)
    }
    private func example(_ value: String, _ info: String) -> some View {
        GridRow { Text(value).font(.system(.body, design: .monospaced)).foregroundStyle(Color.accentColor); Text(info) }
    }
}
