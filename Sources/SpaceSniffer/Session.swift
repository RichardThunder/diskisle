import SwiftUI
import DiskCore
import CoreServices
import UniformTypeIdentifiers

typealias ItemPath = [String]
enum Palette: String, CaseIterable {
    case branch = "按目录配色", kind = "按文件类型配色", classic = "经典配色"
}

struct LocatedItem {
    let path: ItemPath
    let item: DiskItem
}

@MainActor
final class Session: ObservableObject {
    @Published private(set) var source: URL?
    @Published private(set) var report: ScanReport?
    @Published private(set) var volume: Volume?
    @Published private(set) var root: DiskItem?
    @Published private(set) var focus: ItemPath = []
    @Published private(set) var selected: ItemPath?
    @Published private(set) var tags: [ItemPath: Tag] = [:]
    @Published private(set) var scanning = false
    @Published private(set) var filtering = false
    @Published private(set) var exporting = false
    @Published private(set) var changed = false
    @Published private(set) var filterError: String?
    @Published var error: String?
    @Published var query = "" { didSet { if oldValue != query { project(delay: true) } } }
    @Published var metric = Metric.allocated { didSet { project() } }
    @Published var depth = 3
    @Published var palette = Palette.branch
    @Published var listMode = false
    @Published var inspector = true
    @Published var help = false
    @Published var requestSearch = false
    @Published var autoRefresh = false {
        didSet { if changed && autoRefresh { scheduleRefresh() } }
    }
    let hover = HoverState()
    private var scanner: Task<Void, Never>?
    private var projection: Task<Void, Never>?
    private var refresh: Task<Void, Never>?
    private var watcher: DirectoryWatcher?
    private var scanID = UUID()
    private var filterID = UUID()
    private var backStack: [ItemPath] = []
    private var nextStack: [ItemPath] = []

    var canBack: Bool { !backStack.isEmpty }
    var canForward: Bool { !nextStack.isEmpty }
    var current: DiskItem? {
        if let node = root?.find(focus) { return node }
        // A filter with no local hits shouldn't silently jump to another folder.
        guard !query.isEmpty, let original = report?.root.find(focus) else { return nil }
        return DiskItem(folder: original.name, modified: original.modified, children: [])
    }
    var selection: LocatedItem? {
        if let selected, let node = root?.find(selected) { return LocatedItem(path: selected, item: node) }
        return nil
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = "扫描"
        panel.message = "选择要分析的文件夹或磁盘"
        panel.directoryURL = source ?? FileManager.default.homeDirectoryForCurrentUser
        guard panel.runModal() == .OK, let url = panel.url else { return }
        scan(url)
    }

    func home() {
        scanID = UUID()
        filterID = UUID()
        scanner?.cancel()
        projection?.cancel()
        refresh?.cancel()
        watcher = nil
        source = nil
        report = nil
        volume = nil
        root = nil
        focus = []
        selected = nil
        tags = [:]
        hover.item = nil
        query = ""
        filterError = nil
        scanning = false
        filtering = false
        changed = false
        backStack = []
        nextStack = []
    }

    func scan(_ location: URL) {
        let url = location.standardizedFileURL.resolvingSymlinksInPath()
        guard url.isFileURL, (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            error = "无法打开此位置，请选择可访问的磁盘或文件夹。\n\(url.path)"
            return
        }
        if source != url {
            home()
            listMode = false
            source = url
            if url.path == "/" || (try? url.resourceValues(forKeys: [.isVolumeKey]).isVolume) == true {
                volume = Volume(url)
            }
        }
        scanner?.cancel()
        refresh?.cancel()
        changed = false
        scanning = true
        let id = UUID()
        scanID = id
        watcher = DirectoryWatcher(url: url) { [weak self] in
            guard let self, self.scanID == id else { return }
            if !self.changed { self.changed = true }
            if self.autoRefresh && !self.scanning { self.scheduleRefresh() }
        }
        let deliver: @Sendable (ScanReport, Bool) -> Void = { [weak self] snapshot, done in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.scanID == id else { return }
                self.report = snapshot
                self.scanning = !done
                if done, self.volume != nil { self.volume = Volume(url) }
                // During a rescan, retain an existing zoomed-in view until
                // the walker reaches that directory, then refresh in place.
                if done || snapshot.root.find(self.focus) != nil {
                    if done || !self.filtering { self.project() }
                }
                if done && self.autoRefresh && self.changed && !snapshot.stopped { self.scheduleRefresh() }
            }
        }
        scanner = Task.detached(priority: .userInitiated) {
            let result = Scanner.scan(url, cancelled: { Task.isCancelled }, progress: { deliver($0, false) })
            deliver(result, true)
        }
    }

    func stopOrRefresh() {
        if scanning { autoRefresh = false; scanner?.cancel() }
        else if let source { scan(source) }
    }

    private func scheduleRefresh() {
        guard refresh == nil || refresh?.isCancelled == true else { return }
        refresh = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self else { return }
            self.refresh = nil
            if self.autoRefresh, !self.scanning, self.changed, let source = self.source { self.scan(source) }
        }
    }

    private func project(delay: Bool = false) {
        let id = UUID()
        filterID = id
        projection?.cancel()
        filtering = false
        filterError = nil
        guard let raw = report?.root else { return }
        let filter: DiskFilter
        do { filter = try DiskFilter(query) } catch {
            filterError = error.localizedDescription
            return
        }
        let metric = metric, tags = tags
        if filter.isEmpty && metric == .allocated {
            install(raw)
            return
        }
        filtering = true
        projection = Task.detached(priority: .userInitiated) { [weak self] in
            if delay { try? await Task.sleep(for: .milliseconds(190)) }
            guard !Task.isCancelled,
                  let tree = try? filter.apply(to: raw, metric: metric, tags: tags, cancelled: { Task.isCancelled })
            else { return }
            await self?.finish(tree, id: id)
        }
    }

    private func finish(_ tree: DiskItem, id: UUID) {
        guard filterID == id else { return }
        filtering = false
        install(tree)
    }

    private func install(_ tree: DiskItem) {
        root = tree
        while !focus.isEmpty && tree.find(focus) == nil && report?.root.find(focus) == nil { focus.removeLast() }
        if let selected, tree.find(selected) == nil { self.selected = nil }
        hover.item = nil
    }

    func select(_ path: ItemPath?) {
        selected = path
    }
    func zoom(_ path: ItemPath, remember: Bool = true) {
        guard let node = root?.find(path) ?? report?.root.find(path), node.isDirectory else { return }
        if remember && focus != path {
            backStack.append(focus)
            nextStack = []
        }
        focus = path
        selected = nil
        hover.item = nil
    }
    func back() {
        while let path = backStack.popLast() {
            if report?.root.find(path) != nil { nextStack.append(focus); zoom(path, remember: false); return }
        }
        objectWillChange.send()
    }
    func forward() {
        while let path = nextStack.popLast() {
            if report?.root.find(path) != nil { backStack.append(focus); zoom(path, remember: false); return }
        }
        objectWillChange.send()
    }
    func up() { if !focus.isEmpty { zoom(Array(focus.dropLast())) } }

    func url(_ path: ItemPath) -> URL? {
        guard let source else { return nil }
        return path.reduce(source) { $0.appendingPathComponent($1) }
    }
    func reveal(_ path: ItemPath) {
        if let url = url(path) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
    func copyPath(_ path: ItemPath) {
        guard let url = url(path) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }
    func tag(_ path: ItemPath, _ color: Tag?) {
        tags[path] = tags[path] == color ? nil : color
        if query.contains(":") { project() }
    }
    func clearTags() {
        tags.removeAll()
        if query.contains(":") { project() }
    }

    func export() {
        guard !exporting, let current, let source = url(focus) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "SpaceSniffer - \(current.name).csv"
        panel.prompt = "导出"
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        exporting = true
        Task {
            do {
                try await Task.detached(priority: .utility) {
                    try CSVReport.write(current, at: source, to: dest)
                }.value
            } catch { self.error = error.localizedDescription }
            exporting = false
        }
    }

    deinit { scanner?.cancel(); projection?.cancel(); refresh?.cancel() }
}

final class HoverState: ObservableObject {
    @Published var item: LocatedItem?
}

// File events can be coalesced or dropped. Treat them as an invalidation
// signal instead of trying to replay individual changes into the tree.
private final class DirectoryWatcher {
    private var stream: FSEventStreamRef?
    private final class Callback {
        let action: () -> Void
        init(_ action: @escaping () -> Void) { self.action = action }
    }
    init?(url: URL, action: @escaping () -> Void) {
        let box = Callback(action)
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(box).toOpaque(),
            retain: { p in _ = Unmanaged<Callback>.fromOpaque(p!).retain(); return p },
            release: { p in Unmanaged<Callback>.fromOpaque(p!).release() }, copyDescription: nil)
        let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagIgnoreSelf)
        let created = withExtendedLifetime(box) {
            FSEventStreamCreate(nil, { _, context, count, _, flags, _ in
                let history = FSEventStreamEventFlags(kFSEventStreamEventFlagHistoryDone)
                guard (0..<count).contains(where: { flags[$0] & history == 0 }) else { return }
                if let context { Unmanaged<Callback>.fromOpaque(context).takeUnretainedValue().action() }
            }, &context, [url.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 1.0, flags)
        }
        guard let created else { return nil }
        FSEventStreamSetDispatchQueue(created, .main)
        guard FSEventStreamStart(created) else {
            FSEventStreamInvalidate(created)
            FSEventStreamRelease(created)
            return nil
        }
        stream = created
    }
    deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}
