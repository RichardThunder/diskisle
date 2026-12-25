import XCTest
import CoreGraphics
@testable import DiskCore

final class DiskCoreTests: XCTestCase {
    private let fm = FileManager.default
    private var dir: URL!

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
    }

    override func tearDownWithError() throws { try fm.removeItem(at: dir) }

    func testWalk() throws {
        let sub = dir.appendingPathComponent("子目录")
        try fm.createDirectory(at: sub, withIntermediateDirectories: true)
        let file = sub.appendingPathComponent("big.bin")
        try Data(repeating: 42, count: 5012).write(to: file)
        try Data().write(to: sub.appendingPathComponent(".隐藏"))
        try fm.linkItem(at: file, to: sub.appendingPathComponent("copy"))
        try fm.createSymbolicLink(at: sub.appendingPathComponent("loop"), withDestinationURL: dir)
        var partial: [ScanReport] = []
        let result = Scanner.scan(dir, interval: 0, progress: { partial.append($0) })
        XCTAssertEqual(result.root.files, 2)
        XCTAssertEqual(result.root.folders, 1)
        XCTAssertEqual(result.root.logical, 5012)
        XCTAssertEqual(result.root.find(["子目录", ".隐藏"])?.allocated, 0)
        XCTAssertGreaterThanOrEqual(result.root.allocated, 5012)
        XCTAssertEqual(result.skipped, 2)
        XCTAssertEqual(result.errorCount, 0)
        XCTAssertTrue(partial.allSatisfy { $0.root.logical <= 5012 })
        XCTAssertEqual(partial.first?.root.files, 0)
        XCTAssertEqual(partial.last?.root.files, 2)
    }

    func testStopAndMissing() throws {
        for i in 0..<10 { try Data([0]).write(to: dir.appendingPathComponent("\(i)")) }
        var cancel = false
        let report = Scanner.scan(dir, interval: 0, cancelled: { cancel }, progress: { cancel = $0.root.files == 3 })
        XCTAssertTrue(report.stopped)
        XCTAssertEqual(report.root.files, 3)
        XCTAssertEqual(Scanner.scan(dir.appendingPathComponent("missing")).errorCount, 1)
    }

    private var root: DiskItem {
        let a = DiskItem(file: "Pic.JPG", modified: 10, allocated: 4096, logical: 100)
        let b = DiskItem(file: "Movie.mov", modified: 900000, allocated: 8192, logical: 7000)
        let c = DiskItem(file: "data", modified: 200, allocated: 0, logical: 5000000)
        let album = DiskItem(folder: "Album", modified: 0, children: [b,a])
        return DiskItem(folder: "Root", modified: 0, children: [c,album])
    }

    func testFilter() throws {
        let filter = try DiskFilter("*.jpg;*.mov;>3kb;<5kb;>1day", now: Date(timeIntervalSince1970: 900100))
        let result = try filter.apply(to: root)
        XCTAssertEqual(result.files, 1)
        XCTAssertEqual(result.allocated, 4096)
        XCTAssertEqual(result.find(["Album","Pic.JPG"])?.logical, 100)
        XCTAssertEqual(try DiskFilter("\\Album;|*.jpg").apply(to: root).logical, 7000)
        XCTAssertEqual(try DiskFilter("album").apply(to: root).files, 2)
        XCTAssertEqual(try DiskFilter("P?c.*").apply(to: root).files, 1)
        XCTAssertEqual(try DiskFilter(">1MB").apply(to: root, metric: .logical).files, 1)
        XCTAssertEqual(try DiskFilter("").apply(to: root, metric: .logical).children.first?.name, "data")
        XCTAssertThrowsError(try DiskFilter(">ab"))
        XCTAssertThrowsError(try DiskFilter(":notag"))
        XCTAssertThrowsError(try filter.apply(to: root, cancelled: { true }))
    }

    func testTagInheritance() throws {
        let tags: [[String]: Tag] = [["Album"]: .red, ["Album","Movie.mov"]: .blue]
        XCTAssertEqual(try DiskFilter(":red").apply(to: root, tags: tags).files, 2)
        XCTAssertEqual(try DiskFilter(":all;|:blue").apply(to: root, tags: tags).files, 1)
        XCTAssertEqual(try DiskFilter("|:red").apply(to: root, tags: tags).files, 1)
        XCTAssertEqual(try DiskFilter(":green").apply(to: root, tags: tags).files, 0)
    }

    func testLayout() {
        let bounds = CGRect(x: 3, y: 5, width: 755, height: 611)
        XCTAssertTrue(Treemap.rectangles([0], in: bounds).isEmpty)
        for values: [Int64] in [[32], [50,30,11,8,1], Array(repeating: 12, count: 150), [1000000000, 3, 1]] {
            let rects = Treemap.rectangles(values, in: bounds)
            XCTAssertEqual(rects.count, values.count)
            for (i, rect) in rects.enumerated() {
                XCTAssertTrue(bounds.insetBy(dx: -0.001, dy: -0.001).contains(rect))
                XCTAssertEqual(rect.width * rect.height, bounds.width * bounds.height * Double(values[i]) /
                    Double(values.reduce(0,+)), accuracy: 0.001)
                for next in rects.dropFirst(i+1) {
                    XCTAssertTrue(rect.insetBy(dx: 0.000001, dy: 0.000001).intersection(next).isEmpty)
                }
            }
        }
    }

    func testCSV() throws {
        let out = dir.appendingPathComponent("export.csv")
        try Data("old".utf8).write(to: out)
        try CSVReport.write(try DiskFilter("*.jpg").apply(to: root), at: dir.appendingPathComponent("a\"b,c"), to: out)
        let text = try String(contentsOf: out, encoding: .utf8)
        XCTAssertTrue(text.contains("a\"\"b,c/Album/Pic.JPG"))
        XCTAssertFalse(text.contains("Movie.mov"))
    }
}

extension DiskCoreTests {
    func testSparseFileAndProjection() throws {
        let file = dir.appendingPathComponent("sparse.bin")
        try Data([1, 2]).write(to: file)
        let handle = try FileHandle(forWritingTo: file)
        try handle.seek(toOffset: 16 * 1024 * 1024)
        try handle.write(contentsOf: Data([3]))
        try handle.close()
        var statInfo = stat()
        XCTAssertEqual(lstat(file.path, &statInfo), 0)
        let result = Scanner.scan(dir)
        XCTAssertEqual(result.root.logical, 16 * 1024 * 1024 + 1)
        XCTAssertEqual(result.root.allocated, statInfo.st_blocks * 512)
        XCTAssertEqual(try DiskFilter(">16MiB").apply(to: result.root, metric: .logical).files, 1)
        XCTAssertEqual(try DiskFilter("<16MB").apply(to: result.root, metric: .logical).files, 0)
    }

    func testNestedSnapshots() throws {
        var folder = dir!
        for i in 1...20 {
            folder = folder.appendingPathComponent(String(i))
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            try Data(repeating: 1, count: i).write(to: folder.appendingPathComponent("item"))
        }
        var reports = [ScanReport]()
        let result = Scanner.scan(dir, interval: 0, progress: { reports.append($0) })
        XCTAssertEqual(result.root.files, 20)
        XCTAssertEqual(result.root.folders, 20)
        XCTAssertEqual(result.root.logical, 210)
        XCTAssertEqual(reports.map(\.root.logical), reports.map(\.root.logical).sorted())
        XCTAssertEqual(reports.first?.root.logical, 0)
    }
}
