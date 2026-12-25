import SwiftUI
import DiskCore

struct Inspector: View {
    @ObservedObject var model: Session
    let current: DiskItem
    private var entry: LocatedItem { model.selection ?? LocatedItem(path: model.focus, item: current) }

    var body: some View {
        let path = entry.path, item = entry.item
        let bytesUsed = item.size(model.metric)
        let denominator = model.selection == nil ? (model.root ?? current) : current
        let ratio = fraction(bytesUsed, denominator.size(model.metric))
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(model.selection == nil ? "当前位置" : "所选项目").foregroundStyle(.secondary).font(.subheadline)
                    Spacer()
                    if model.selection != nil {
                        ToolButton("xmark.circle.fill", "取消选择") { model.select(nil) }
                    }
                }.frame(height: 24)
                HStack(spacing: 9) {
                    Image(systemName: FileKind.kind(of: item).symbol).font(.title2).foregroundStyle(Color.accentColor)
                    Text(item.name).font(.system(size: 15, weight: .semibold)).lineLimit(2).truncationMode(.middle)
                }.help(model.url(path)?.path ?? "")
                VStack(alignment: .leading, spacing: 7) {
                    Text(bytes(bytesUsed)).font(.system(size: 27, weight: .bold, design: .rounded)).monospacedDigit()
                    Bar(value: ratio)
                    Text("占\(model.selection == nil ? "扫描结果" : "当前目录")的 \(percent(ratio))")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                VStack(spacing: 9) {
                    line("磁盘占用", bytes(item.allocated))
                    line("文件大小", bytes(item.logical))
                    if item.isDirectory {
                        line("文件", item.files.formatted())
                        line("文件夹", item.folders.formatted())
                    }
                    if item.modified > 0 {
                        line("修改时间", Date(timeIntervalSince1970: Double(item.modified))
                            .formatted(.dateTime.year().month(.twoDigits).day().locale(Locale(identifier: "zh_CN"))))
                    }
                }
                HStack(spacing: 6) {
                    if item.isDirectory && path != model.focus {
                        Button("进入目录") { model.zoom(path) }.buttonStyle(.borderedProminent)
                    }
                    Button("在访达中显示") { model.reveal(path) }
                    Spacer(minLength: 0)
                    ToolButton("doc.on.doc", "复制路径") { model.copyPath(path) }
                }
                if path != [] {
                    HStack(spacing: 10) {
                        Text("标记").foregroundStyle(.secondary)
                        Spacer()
                        ForEach(Tag.allCases, id: \.self) { tag in
                            Button { model.tag(path, tag) } label: {
                                Circle().fill(tag.color).frame(width: 15, height: 15)
                                    .overlay {
                                        if model.tags[path] == tag { Image(systemName: "checkmark").foregroundStyle(.white).font(.system(size: 10,weight: .bold)) }
                                    }
                            }.buttonStyle(.plain).help(tag.title + "标记")
                        }
                    }
                }
                Divider()
                if path.isEmpty, let volume = model.volume, volume.total > 0 {
                    CapacitySummary(volume: volume, scanned: model.report?.root.allocated ?? 0, scanning: model.scanning)
                    Divider()
                }
                if item.isDirectory, !item.children.isEmpty {
                    HStack {
                        Text("占用排行").font(.headline)
                        Spacer()
                        Button("全部 \(item.children.count.formatted()) 项") {
                            model.zoom(path)
                            model.listMode = true
                        }.buttonStyle(.link).font(.system(size: 12))
                    }
                    ForEach(Array(item.children.prefix(12).enumerated()), id: \.offset) { index, child in
                        let tint = Color(nsColor: Swatches.tint(child, index: index, palette: model.palette))
                        let childPath = path + [child.name]
                        Button {
                            model.select(childPath)
                        } label: {
                            VStack(spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: FileKind.kind(of: child).symbol).foregroundStyle(tint).frame(width: 15)
                                    Text(child.name).lineLimit(1).truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Text(bytes(child.size(model.metric))).foregroundStyle(.secondary)
                                }.font(.system(size: 12))
                                Bar(value: fraction(child.size(model.metric), bytesUsed), color: tint)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).help(child.name)
                            .contextMenu { ItemMenu(model: model, node: child, path: childPath) }
                    }
                } else if !item.isDirectory {
                    Text("文件路径").font(.headline)
                    Text(model.url(path)?.path ?? "").textSelection(.enabled).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.padding(17)
        }.background(.background.opacity(0.45))
    }
    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
    }
}

struct ItemMenu: View {
    @ObservedObject var model: Session
    let node: DiskItem
    let path: ItemPath
    var body: some View {
        if node.isDirectory { Button("进入文件夹") { model.zoom(path) } }
        Button("在访达中显示") { model.reveal(path) }
        Button("复制路径") { model.copyPath(path) }
        Divider()
        ForEach(Tag.allCases, id: \.self) { color in
            Button { model.tag(path, color) } label: {
                Label(color.title + "标记", systemImage: model.tags[path] == color ? "checkmark.circle.fill" : "circle.fill")
            }
        }
    }
}

struct ItemListing: View {
    @ObservedObject var model: Session
    let current: DiskItem
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("名称")
                Spacer()
                Text("占比").frame(width: 95)
                Text("文件数").frame(width: 74, alignment: .trailing)
                Text(model.metric.rawValue + " ↓").frame(width: 96, alignment: .trailing)
            }.font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                .padding(.horizontal, 21).padding(.vertical, 9)
            Divider()
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(current.children.indices, id: \.self) { i in
                        let child = current.children[i]
                        let path = model.focus + [child.name]
                        let value = child.size(model.metric)
                        let ratio = fraction(value, current.size(model.metric))
                        let color = Color(nsColor: Swatches.tint(child, index: i, palette: model.palette))
                        HStack {
                            Image(systemName: FileKind.kind(of: child).symbol).foregroundStyle(color).frame(width: 18)
                            Text(child.name).lineLimit(1).truncationMode(.middle)
                            if let tag = model.tags[path] { Circle().fill(tag.color).frame(width: 8,height: 8) }
                            Spacer(minLength: 0)
                            HStack {
                                Bar(value: ratio, color: color)
                                Text(percent(ratio)).font(.system(size: 11)).frame(width: 49,alignment: .trailing)
                            }.frame(width: 95)
                            Text(child.isDirectory ? child.files.formatted() : "–").foregroundStyle(.secondary)
                                .frame(width: 74, alignment: .trailing)
                            Text(bytes(value)).monospacedDigit().frame(width: 96, alignment: .trailing)
                        }.padding(.horizontal, 12).frame(height: 34)
                            .background(model.selected == path ? Color.accentColor.opacity(0.16) :
                                Color.primary.opacity(i % 2 == 0 ? 0.035 : 0), in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) {
                                if child.isDirectory { model.zoom(path) } else { model.reveal(path) }
                            }
                            .onTapGesture { model.select(path) }
                            .contextMenu { ItemMenu(model: model, node: child, path: path) }
                    }
                }.padding(8)
            }.id(model.focus)
        }
    }
}

/// Always compare physical sizes on the whole volume. A search or a change
/// of the treemap's metric should never change the apparent free space.
private struct CapacitySummary: View {
    let volume: Volume
    let scanned: Int64
    let scanning: Bool

    var body: some View {
        let free = min(volume.total, max(0, volume.free))
        let used = volume.total - free
        let rest = max(0, used - scanned)
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("磁盘容量").font(.headline)
                Spacer()
                Text(bytes(volume.total)).foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Color.accentColor.frame(width: geo.size.width * fraction(min(used,scanned),volume.total))
                    Color.secondary.opacity(0.55).frame(width: geo.size.width * fraction(rest,volume.total))
                    Color.teal
                }.clipShape(Capsule())
            }.frame(height: 8)
            row("已统计", scanned, color: .accentColor)
            if scanned <= used {
                row(scanning ? "其余已用空间" : "未计入文件的空间", rest, color: .secondary.opacity(0.55))
            } else {
                Text("文件占用合计超过卷已用空间，可能包含共享数据块。").foregroundStyle(.secondary)
            }
            row("可用", free, color: .teal)
        }.font(.system(size: 12))
            .help("以整卷磁盘占用统计。磁盘快照、共享数据、系统开销和没有读取权限的目录都可能造成差额。")
    }

    private func row(_ name: String, _ size: Int64, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8,height: 8)
            Text(name).foregroundStyle(.secondary)
            Spacer()
            Text(bytes(size)).monospacedDigit()
        }
    }
}
