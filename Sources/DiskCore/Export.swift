import Foundation

public enum CSVReport {
    /// Write in bounded batches to an adjacent temporary file. Replace an
    /// existing export only once the entire report has been written.
    public static func write(_ item: DiskItem, at source: URL, to destination: URL) throws {
        let manager = FileManager.default
        let temp = destination.deletingLastPathComponent().appendingPathComponent(".\(UUID()).tmp")
        try Data().write(to: temp, options: .withoutOverwriting)
        defer { try? manager.removeItem(at: temp) }
        let file = try FileHandle(forWritingTo: temp)
        var buffer = "\u{FEFF}路径,类型,磁盘占用(字节),文件大小(字节),文件数,修改时间(UTC)\r\n"
        let date = ISO8601DateFormatter()
        func append(_ node: DiskItem, path: String) throws {
            let escaped = path.replacingOccurrences(of: "\"", with: "\"\"")
            let type = node.isDirectory ? "文件夹" : "文件"
            let time = date.string(from: Date(timeIntervalSince1970: Double(node.modified)))
            buffer += "\"\(escaped)\",\(type),\(node.allocated),\(node.logical),\(node.files),\(time)\r\n"
            if buffer.utf8.count > 65536 {
                try file.write(contentsOf: Data(buffer.utf8))
                buffer.removeAll(keepingCapacity: true)
            }
            let prefix = path == "/" ? "/" : path + "/"
            for child in node.children { try append(child, path: prefix + child.name) }
        }
        try append(item, path: source.path)
        try file.write(contentsOf: Data(buffer.utf8))
        try file.close()
        if manager.fileExists(atPath: destination.path) {
            _ = try manager.replaceItemAt(destination, withItemAt: temp)
        } else {
            try manager.moveItem(at: temp, to: destination)
        }
    }
}
