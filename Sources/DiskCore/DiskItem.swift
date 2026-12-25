import Foundation

public enum Metric: String, Sendable, CaseIterable {
    case allocated = "磁盘占用"
    case logical = "文件大小"
}

/// Immutable subtrees are shared between scan snapshots and filtered views.
/// Only names are stored, so a long parent path isn't duplicated for each file.
public final class DiskItem: Sendable {
    public let name: String
    public let modified: Int64
    public let allocated: Int64
    public let logical: Int64
    public let files: Int
    public let folders: Int
    public let children: [DiskItem]
    public let isDirectory: Bool

    public init(file name: String, modified: Int64, allocated: Int64, logical: Int64) {
        self.name = name
        self.modified = modified
        self.allocated = allocated
        self.logical = logical
        files = 1
        folders = 0
        children = []
        isDirectory = false
    }

    public init(folder name: String, modified: Int64, children: [DiskItem], metric: Metric = .allocated) {
        self.name = name
        self.modified = modified
        isDirectory = true
        var a: Int64 = 0, l: Int64 = 0
        var f = 0, d = 0
        for item in children {
            a += item.allocated
            l += item.logical
            f += item.files
            d += item.folders + (item.isDirectory ? 1 : 0)
        }
        allocated = a
        logical = l
        files = f
        folders = d
        self.children = children.sorted {
            let x = $0.size(metric), y = $1.size(metric)
            return x == y ? $0.name < $1.name : x > y
        }
    }

    public func size(_ metric: Metric) -> Int64 {
        metric == .allocated ? allocated : logical
    }

    public func find(_ path: [String]) -> DiskItem? {
        var item = self
        for component in path {
            guard let next = item.children.first(where: { $0.name == component }) else { return nil }
            item = next
        }
        return item
    }
}

public enum FileKind: Int, Sendable, CaseIterable {
    case folder, video, audio, image, archive, document, code, other

    public static func kind(of item: DiskItem) -> FileKind {
        if item.isDirectory { return .folder }
        guard let dot = item.name.lastIndex(of: ".") else { return .other }
        switch item.name[item.name.index(after: dot)...].lowercased() {
        case "mp4","mov","avi","mkv","webm","m4v","flv","wmv","mpeg","m2ts": return .video
        case "mp3","m4a","flac","ogg","wav","aac","aiff","opus": return .audio
        case "jpg","jpeg","png","webp","gif","svg","tif","tiff","heic","dng","psd","avif","bmp","raw": return .image
        case "zip","dmg","7z","rar","tar","gz","bz2","xz","iso","pkg","zst": return .archive
        case "pdf","doc","docx","ppt","pptx","xls","xlsx","txt","csv","md","pages","key","numbers","epub","rtf": return .document
        case "swift","c","h","cpp","js","ts","json","css","html","py","rs","java","m","sh","go","rb","xml": return .code
        default: return .other
        }
    }
}
