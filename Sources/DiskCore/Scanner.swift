import Foundation
import DiskWalk

public struct ScanReport: Sendable {
    public let root: DiskItem
    public let warnings: [String]
    public let errorCount: Int
    public let skipped: Int
    public let elapsed: Double
    public let currentPath: String
    public let stopped: Bool
}

private struct LinkID: Hashable {
    let device: Int32
    let inode: UInt64
}

private struct Folder {
    let name: String
    let modified: Int64
    var children: [DiskItem] = []

    func freeze(adding partial: DiskItem? = nil) -> DiskItem {
        var nodes = children
        if let partial { nodes.append(partial) }
        return DiskItem(folder: name, modified: modified, children: nodes)
    }
}

public enum Scanner {
    /// Depth-first walk with periodic snapshots. Only the currently open chain
    /// has to be rebuilt at each update. Cancellation still returns a usable tree.
    public static func scan(_ url: URL, interval: Double = 0.45,
                            cancelled: () -> Bool = { false },
                            progress: (ScanReport) -> Void = { _ in }) -> ScanReport {
        let start = ProcessInfo.processInfo.systemUptime
        let path = url.path
        let title = path == "/" ? (try? url.resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? "/" : url.lastPathComponent
        var stack = [Folder(name: title, modified: 0)]
        var links = Set<LinkID>()
        var warnings: [String] = []
        var errorCount = 0, skipped = 0
        func problem(_ path: String, _ code: Int32) {
            errorCount += 1
            if warnings.count < 100 {
                warnings.append("\(path)  ·  \(String(cString: strerror(code)))")
            }
        }
        func report(_ current: String = "", stopped: Bool = false) -> ScanReport {
            var branch: DiskItem?
            for folder in stack.reversed() { branch = folder.freeze(adding: branch) }
            return ScanReport(root: branch!, warnings: warnings, errorCount: errorCount, skipped: skipped,
                              elapsed: ProcessInfo.processInfo.systemUptime - start,
                              currentPath: current, stopped: stopped)
        }
        guard let walk = walk_open(path) else {
            problem(path, errno)
            return report()
        }
        defer { walk_close(walk) }
        var entry = WalkEntry()
        var nextUpdate = start + interval
        var iterations = 0
        func closeFolder() {
            let item = stack.removeLast().freeze()
            stack[stack.count - 1].children.append(item)
        }
        while true {
            if cancelled() { return report(stopped: true) }
            errno = 0
            guard walk_next(walk, &entry) else {
                if errno != 0 { problem(path, errno) }
                break
            }
            let depth = Int(entry.depth)
            switch entry.kind {
            case WalkEnter:
                if depth == 0 {
                    stack[0] = Folder(name: title, modified: entry.modified)
                } else {
                    stack.append(Folder(name: String(cString: entry.name), modified: entry.modified))
                }
            case WalkLeave:
                // Skipped mounts may produce a postorder event without an enter.
                if depth > 0 && stack.count == depth + 1 { closeFolder() }
            case WalkProblem:
                problem(String(cString: entry.path), entry.error)
                if depth > 0 && stack.count == depth + 1 { closeFolder() }
            case WalkFile:
                if depth == 0 {
                    problem(path, ENOTDIR)
                } else if entry.linked && !links.insert(LinkID(device: entry.device, inode: entry.inode)).inserted {
                    skipped += 1
                } else {
                    stack[stack.count - 1].children.append(
                        DiskItem(file: String(cString: entry.name), modified: entry.modified,
                                 allocated: max(0, entry.allocated), logical: max(0, entry.logical)))
                }
            default: skipped += 1
            }
            iterations += 1
            if iterations % 256 == 0 || interval == 0 {
                let now = ProcessInfo.processInfo.systemUptime
                if interval == 0 || now >= nextUpdate {
                    progress(report(String(cString: entry.path)))
                    let end = ProcessInfo.processInfo.systemUptime
                    nextUpdate = end + max(interval, (end - now) * 5)
                }
            }
        }
        return report()
    }
}
