import SwiftUI
import DiskCore

@main struct SpaceSnifferApp: App {
    var body: some Scene {
        WindowGroup("SpaceSniffer") {
            Workspace()
        }
        .defaultSize(width: 1120, height: 728)
        .commands { DiskCommands() }
    }
}

private struct Workspace: View {
    @StateObject private var model = Session()
    @State private var targeted = false
    @State private var initialized = false

    var body: some View {
        Group {
            if model.source != nil { Analyzer(model: model) }
            else { Launcher(model: model) }
        }
        .frame(minWidth: 890, maxWidth: .infinity, minHeight: 560, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: 14).fill(Color.accentColor.opacity(0.13))
                    .strokeBorder(Color.accentColor, lineWidth: 3).padding(6).allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, url.isFileURL else { return false }
            model.scan(url)
            return true
        } isTargeted: { targeted = $0 }
        .onOpenURL { url in if url.isFileURL { model.scan(url) } }
        .onAppear {
            guard !initialized else { return }
            initialized = true
            if let i = CommandLine.arguments.firstIndex(of: "--scan"), CommandLine.arguments.indices.contains(i+1) {
                model.scan(URL(fileURLWithPath: CommandLine.arguments[i+1]))
            }
        }
        .onDisappear { model.home() }
        .focusedSceneObject(model)
        .sheet(isPresented: $model.help) { Guide() }
        .alert("SpaceSniffer", isPresented: Binding(get: { model.error != nil },
                                                  set: { if !$0 { model.error = nil } })) {
            Button("好") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
}

private struct DiskCommands: Commands {
    @FocusedObject var model: Session?
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("选择文件夹…") { model?.choose() }.keyboardShortcut("o")
            Button("选择扫描位置") { model?.home() }.keyboardShortcut("o", modifiers: [.option,.command])
            Button("导出当前结果…") { model?.export() }.keyboardShortcut("e")
                .disabled(model?.current == nil || model?.exporting == true || model?.filtering == true || model?.filterError != nil)
        }
        CommandMenu("浏览") {
            Group {
                Button("后退") { model?.back() }.keyboardShortcut("[")
                Button("前进") { model?.forward() }.keyboardShortcut("]")
                Button("上一级") { model?.up() }.keyboardShortcut(.upArrow)
                Button("扫描根目录") { model?.zoom([]) }.keyboardShortcut(.upArrow, modifiers: [.shift,.command])
                Divider()
                Button("重新扫描或停止") { model?.stopOrRefresh() }.keyboardShortcut("r")
                Button("筛选") { model?.requestSearch.toggle() }.keyboardShortcut("f")
                Button("列表与树图切换") { model?.listMode.toggle() }.keyboardShortcut("l")
                Button("显示或隐藏详情") { model?.inspector.toggle() }.keyboardShortcut("i")
                Button("增加层级") { if let model { model.depth = min(model.depth+1,8) } }.keyboardShortcut("+")
                Button("减少层级") { if let model { model.depth = max(model.depth-1,1) } }.keyboardShortcut("-")
            }.disabled(model?.source == nil)
        }
        CommandGroup(replacing: .help) {
            Button("SpaceSniffer 使用指南") { model?.help = true }.keyboardShortcut("?")
        }
    }
}
