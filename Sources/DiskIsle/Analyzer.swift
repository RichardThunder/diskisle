import SwiftUI
import DiskCore

struct Analyzer: View {
    @ObservedObject var model: Session
    @FocusState private var searching: Bool
    @State private var problems = false

    var body: some View {
        VStack(spacing: 0) {
            tools.padding(.horizontal, 13).frame(height: 49)
            Divider()
            HStack(spacing: 8) {
                breadcrumbs
                Spacer(minLength: 0)
                if let current = model.current {
                    Text("\(bytes(current.size(model.metric)))   ·   \(current.files.formatted()) 个文件")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).monospacedDigit()
                }
            }.padding(.horizontal, 18).frame(height: 37)
            Divider()
            if let current = model.current {
                HStack(spacing: 0) {
                    mainPane(current).frame(maxWidth: .infinity,maxHeight: .infinity)
                        .background(Color(nsColor: .textBackgroundColor))
                    if model.inspector {
                        Divider()
                        Inspector(model: model, current: current).frame(width: 254)
                    }
                }
            } else {
                ProgressView("正在读取目录…").frame(maxWidth: .infinity,maxHeight: .infinity)
            }
            if model.scanning || model.filtering {
                ProgressView().progressViewStyle(.linear).controlSize(.small)
            }
            Divider()
            status.padding(.horizontal, 15).frame(height: 33)
        }
        .onChange(of: model.requestSearch) { searching = true }
        .onChange(of: model.selected) { if model.selected != nil { searching = false } }
    }

    @ViewBuilder private func mainPane(_ node: DiskItem) -> some View {
        if let problem = model.filterError {
            message("筛选条件有误", problem, "清除筛选") { model.query = "" }
        } else if node.children.isEmpty && model.scanning {
            ProgressView("正在扫描…")
        } else if node.children.isEmpty && !model.query.isEmpty {
            message("没有匹配的文件", "尝试更改名称、大小或日期条件。", "清除筛选") { model.query = "" }
        } else if node.children.isEmpty && model.report?.errorCount ?? 0 > 0 && model.focus.isEmpty {
            message("无法读取目录", "请检查目录权限，也可以在系统设置中为此应用开启完全磁盘访问权限。", "查看详情") { problems = true }
        } else if node.children.isEmpty {
            message("此文件夹为空", "此处没有可展示的文件或文件夹。", model.focus.isEmpty ? "选择位置" : "上一级") {
                if model.focus.isEmpty { model.home() } else { model.up() }
            }
        } else if model.listMode || node.size(model.metric) == 0 {
            ItemListing(model: model, current: node)
        } else {
            VStack(spacing: 0) {
                SpaceMap(model: model, node: node).padding(8).clipped()
                if model.palette == .kind {
                    HStack(spacing: 13) {
                        ForEach(FileKind.allCases, id: \.self) { type in
                            HStack(spacing: 4) {
                                Circle().fill(Color(nsColor: Swatches.kindColor(type))).frame(width: 8, height: 8)
                                Text(type.title)
                            }
                        }
                    }.font(.system(size: 11)).foregroundStyle(.secondary).padding(.bottom, 10)
                }
            }
        }
    }

    private func message(_ title: String, _ text: String, _ button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 13) {
            Image(systemName: "folder.badge.questionmark").font(.system(size: 38)).foregroundStyle(.secondary)
            Text(title).font(.title3.bold())
            Text(text).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(button, action: action)
        }.padding(32)
    }

    private var tools: some View {
        HStack(spacing: 4) {
            ToolButton("square.grid.2x2", "选择扫描位置", action: model.home)
            ToolButton("folder.badge.plus", "选择文件夹  ⌘O", action: model.choose)
            Divider().frame(height: 20).padding(.horizontal, 5)
            ToolButton("chevron.left", "后退  ⌘[", action: model.back).disabled(!model.canBack)
            ToolButton("chevron.right", "前进  ⌘]", action: model.forward).disabled(!model.canForward)
            ToolButton("arrow.up", "上一级  ⌘↑", action: model.up).disabled(model.focus.isEmpty)
            ToolButton(model.scanning ? "stop.circle.fill" : "arrow.clockwise", model.scanning ? "停止扫描" : "重新扫描",
                       action: model.stopOrRefresh)
            Divider().frame(height: 20).padding(.horizontal, 5)
            Picker("视图", selection: $model.listMode) {
                Image(systemName: "rectangle.3.group.fill").tag(false).help("矩形树图")
                Image(systemName: "list.bullet").tag(true).help("列表")
            }.pickerStyle(.segmented).labelsHidden().fixedSize()
            HStack(spacing: 0) {
                ToolButton("minus", "减少一层") { model.depth -= 1 }.disabled(model.depth <= 1)
                Text("\(model.depth) 层").font(.system(size: 12, weight: .medium)).fixedSize()
                ToolButton("plus", "增加一层") { model.depth += 1 }.disabled(model.depth >= 8)
            }.disabled(model.listMode)
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("筛选，如 *.zip;>100mb", text: $model.query).textFieldStyle(.plain)
                    .focused($searching).onSubmit { searching = false }
                    .onExitCommand { model.query = ""; searching = false }
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain)
                }
            }.padding(.horizontal, 9).frame(minWidth: 148, idealWidth: 245, maxWidth: 315).frame(height: 29)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
                .overlay { if searching { RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor, lineWidth: 1.6) } }
            Menu {
                Picker("统计方式", selection: $model.metric) {
                    ForEach(Metric.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
                Divider()
                Picker("配色", selection: $model.palette) {
                    ForEach(Palette.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
                Divider()
                Toggle("内容变化时自动重扫", isOn: $model.autoRefresh)
                Button("清除所有标记") { model.clearTags() }.disabled(model.tags.isEmpty)
                Button("使用指南") { model.help = true }
            } label: { Image(systemName: "slider.horizontal.3").font(.system(size: 16)).frame(width: 30,height: 29) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("显示与扫描选项")
            ToolButton("square.and.arrow.up", "导出当前结果为 CSV", action: model.export)
                .disabled(model.exporting || model.filtering || model.current == nil || model.filterError != nil)
            ToolButton("sidebar.right", "显示或隐藏详情", active: model.inspector) { model.inspector.toggle() }
        }
    }

    private var breadcrumbs: some View {
        HStack(spacing: 8) {
            Button { model.zoom([]) } label: {
                Label(model.root?.name ?? model.source?.lastPathComponent ?? "磁盘",
                      systemImage: model.source?.path == "/" ? "internaldrive" : "folder.fill")
                    .labelStyle(.titleAndIcon).lineLimit(1).truncationMode(.middle)
            }.buttonStyle(.plain).foregroundStyle(Color.accentColor)
            if model.focus.count > 3 {
                Menu("…") {
                    ForEach(0..<(model.focus.count-3), id: \.self) { index in
                        Button(model.focus[index]) { model.zoom(Array(model.focus.prefix(index+1))) }
                    }
                }.menuStyle(.borderlessButton).fixedSize()
            }
            ForEach(Array(model.focus.indices.suffix(3)), id: \.self) { index in
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                Button(model.focus[index]) { model.zoom(Array(model.focus.prefix(index+1))) }
                    .buttonStyle(.plain).lineLimit(1).truncationMode(.middle)
            }
        }
    }

    private var status: some View {
        HStack(spacing: 12) {
            if model.exporting { Text("正在导出…") }
            else if model.scanning {
                Text("扫描中").foregroundStyle(Color.accentColor)
                Text(model.report?.currentPath ?? model.source?.path ?? "").lineLimit(1).truncationMode(.middle)
            } else if model.filtering { Text("正在筛选…") }
            else if let report = model.report {
                Label(report.stopped ? "已停止 · 部分结果" : String(format: "扫描完成  %.1f 秒", report.elapsed),
                      systemImage: report.stopped ? "pause.circle" : "checkmark.circle")
                    .fixedSize()
                Divider().frame(height: 13)
                HoverLabel(model: model, hover: model.hover)
            }
            Spacer(minLength: 2)
            if model.changed && !model.scanning {
                Button("内容已变化，重新扫描", action: model.stopOrRefresh).buttonStyle(.link)
            }
            if let report = model.report, report.errorCount + report.skipped > 0 {
                Button { problems.toggle() } label: {
                    Label(report.errorCount > 0 ? "\(report.errorCount) 项无法读取" : "跳过 \(report.skipped) 项",
                          systemImage: report.errorCount > 0 ? "exclamationmark.triangle.fill" : "info.circle")
                        .foregroundStyle(report.errorCount > 0 ? Color.orange : Color.secondary)
                }.buttonStyle(.plain).popover(isPresented: $problems) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("扫描详情").font(.headline)
                        Text("跳过了 \(report.skipped) 项，包括符号链接、重复的硬链接、其他挂载点及特殊文件。")
                        if report.errorCount > 0 {
                            Text("\(report.errorCount) 项读取失败，最多显示前 100 项。受保护目录可能需要在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中授权。")
                            ScrollView { Text(report.warnings.joined(separator: "\n\n")).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }.frame(height: 180)
                        }
                    }.padding(18).frame(width: 390)
                }
            }
            Text(model.metric.rawValue).fixedSize()
            Button { model.help = true } label: { Image(systemName: "questionmark.circle") }.buttonStyle(.plain)
        }.font(.system(size: 12)).foregroundStyle(.secondary)
    }
}

private struct HoverLabel: View {
    let model: Session
    @ObservedObject var hover: HoverState
    var body: some View {
        if let entry = hover.item {
            Text("\(model.url(entry.path)?.path ?? "")   ·   \(bytes(entry.item.size(model.metric)))")
                .lineLimit(1).truncationMode(.middle)
        } else {
            Text(model.listMode ? "双击进入文件夹，右键查看更多操作" : "单击展开，双击进入，右键查看更多操作").lineLimit(1)
        }
    }
}
