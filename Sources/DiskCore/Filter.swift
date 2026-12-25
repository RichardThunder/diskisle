import Foundation

public enum Tag: String, CaseIterable, Sendable {
    case red, yellow, green, blue
    public var title: String {
        switch self {
        case .red: return "红色"
        case .yellow: return "黄色"
        case .green: return "绿色"
        case .blue: return "蓝色"
        }
    }
}

public struct FilterError: LocalizedError {
    public let term: String
    public var errorDescription: String? { "无法识别筛选条件「\(term)」" }
}

public struct DiskFilter: Sendable {
    private struct Mask: Sendable {
        let text: String
        let wildcard: Bool
        init(_ text: String) {
            self.text = text.precomposedStringWithCanonicalMapping
            wildcard = text.contains("*") || text.contains("?")
        }
        func matches(_ name: String) -> Bool {
            if !wildcard { return name.localizedCaseInsensitiveContains(text) }
            return fnmatch(text, name.lowercased().precomposedStringWithCanonicalMapping, 0) == 0
        }
    }

    private struct Limit: Sendable {
        let age: Bool
        let compare: String
        let value: Double
        let negate: Bool
        func accepts(bytes: Int64, seconds: Double) -> Bool {
            let n = age ? seconds : Double(bytes)
            switch compare {
            case ">": return (n > value) != negate
            case "<": return (n < value) != negate
            case ">=": return (n >= value) != negate
            default: return (n <= value) != negate
            }
        }
    }

    private var names: [Mask] = [], excluded: [Mask] = []
    private var directories: [Mask] = [], ignored: [Mask] = []
    private var colors: Set<Tag> = [], hiddenColors: Set<Tag> = []
    private var limits: [Limit] = []
    private let now: Double
    public let isEmpty: Bool
    public var usesTags: Bool { !colors.isEmpty || !hiddenColors.isEmpty }

    public init(_ query: String, now: Date = Date()) throws {
        self.now = now.timeIntervalSince1970
        let terms = query.components(separatedBy: CharacterSet(charactersIn: ";；"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty }
        isEmpty = terms.isEmpty
        for term in terms {
            let negated = term.hasPrefix("|")
            let s = negated ? term.dropFirst().trimmingCharacters(in: .whitespaces) : term
            guard !s.isEmpty else { throw FilterError(term: term) }
            if s.hasPrefix(":") {
                let token = String(s.dropFirst()).replacingOccurrences(of: "tag:", with: "")
                let tags: [Tag]
                if token == "all" || token == "a" {
                    tags = Tag.allCases
                } else if let tag = Tag.allCases.enumerated().first(where: {
                    [$0.element.rawValue, $0.element.title, String($0.element.rawValue.prefix(1)), String($0.offset+1)].contains(token)
                })?.element {
                    tags = [tag]
                } else { throw FilterError(term: term) }
                if negated { hiddenColors.formUnion(tags) } else { colors.formUnion(tags) }
            } else if s.hasPrefix("\\") || s.hasPrefix("/") {
                guard s.count > 1 else { throw FilterError(term: term) }
                let mask = Mask(String(s.dropFirst()))
                if negated { ignored.append(mask) } else { directories.append(mask) }
            } else if let pos = s.firstIndex(where: { $0 == ">" || $0 == "<" }) {
                let prefix = s[..<pos].trimmingCharacters(in: .whitespaces)
                let expr = s[pos...].filter { !$0.isWhitespace }
                let compare = String(expr.prefix(while: { "<>=".contains($0) }))
                let rest = expr.dropFirst(compare.count)
                let number = rest.prefix(while: { $0.isNumber || $0 == "." })
                let unit = String(rest.dropFirst(number.count))
                let sizes: [String: Double] = ["":1, "b":1, "kb":1e3, "mb":1e6, "gb":1e9, "tb":1e12,
                    "kib":1024, "mib":1048576, "gib":1073741824, "tib":1099511627776]
                let durations: [String: Double] = ["s":1,"sec":1,"second":1,"m":60,"min":60,"minute":60,
                    "h":3600,"hour":3600,"d":86400,"day":86400,"w":604800,"week":604800,"month":2592000,
                    "y":31536000,"year":31536000]
                let seconds = durations[unit] ?? (unit.hasSuffix("s") ? durations[String(unit.dropLast())] : nil)
                guard ["<",">","<=",">="].contains(compare), let n = Double(number),
                      let factor = sizes[unit] ?? seconds, (n * factor).isFinite,
                      prefix.isEmpty || prefix == (seconds == nil ? "size" : "modify") else { throw FilterError(term: term) }
                limits.append(Limit(age: seconds != nil, compare: compare, value: n * factor, negate: negated))
            } else {
                if negated { excluded.append(Mask(s)) } else { names.append(Mask(s)) }
            }
        }
    }

    /// Keep ancestors of matching leaves and recompute all visible totals.
    /// A folder tag applies to all descendants but never writes Finder metadata.
    public func apply(to root: DiskItem, metric: Metric = .allocated, tags: [[String]: Tag] = [:],
                      cancelled: () -> Bool = { false }) throws -> DiskItem {
        if isEmpty && metric == .allocated { return root }
        let checkTags = usesTags && !tags.isEmpty
        func visit(_ node: DiskItem, path: [String], inFolder: Bool, nameHit: Bool, tagHit: Bool) throws -> DiskItem? {
            if cancelled() { throw CancellationError() }
            let tag = checkTags ? tags[path] : nil
            if let tag, hiddenColors.contains(tag) { return nil }
            let tagged = tagHit || tag.map(colors.contains) == true
            if node.isDirectory {
                if ignored.contains(where: { $0.matches(node.name) }) { return nil }
                let subFolder = inFolder || directories.contains(where: { $0.matches(node.name) })
                let subName = nameHit || names.contains(where: { !$0.wildcard && $0.matches(node.name) })
                var children: [DiskItem] = []
                for child in node.children {
                    if let match = try visit(child, path: checkTags ? path + [child.name] : [],
                                             inFolder: subFolder, nameHit: subName, tagHit: tagged) {
                        children.append(match)
                    }
                }
                if children.isEmpty && !isEmpty { return nil }
                if metric == .allocated && node.children.elementsEqual(children, by: { $0 === $1 }) { return node }
                return DiskItem(folder: node.name, modified: node.modified, children: children, metric: metric)
            }
            guard inFolder, tagged || nameHit || names.contains(where: { $0.matches(node.name) }),
                  !excluded.contains(where: { $0.matches(node.name) }),
                  limits.allSatisfy({ $0.accepts(bytes: node.size(metric), seconds: now - Double(node.modified)) })
            else { return nil }
            return node
        }
        return try visit(root, path: [], inFolder: directories.isEmpty,
                         nameHit: names.isEmpty && colors.isEmpty, tagHit: false)
            ?? DiskItem(folder: root.name, modified: root.modified, children: [])
    }
}
