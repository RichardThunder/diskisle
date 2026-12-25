import XCTest
import DiskCore
@testable import SpaceSniffer

final class SessionTests: XCTestCase {
    @MainActor
    private func ready(_ model: Session) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while (model.scanning || model.filtering) && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(model.scanning || model.filtering)
    }

    @MainActor
    func testHistoryAndFilters() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sub = dir.appendingPathComponent("folder")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try Data([1,2]).write(to: sub.appendingPathComponent("one.txt"))
        try Data([3]).write(to: dir.appendingPathComponent("data.bin"))
        let model = Session()
        defer { model.home() }
        model.scan(dir)
        try await ready(model)
        XCTAssertEqual(model.current?.files, 2)
        model.zoom(["folder"])
        XCTAssertEqual(model.current?.files, 1)
        model.query = "*.bin"
        try await ready(model)
        XCTAssertEqual(model.focus, ["folder"])
        XCTAssertEqual(model.current?.files, 0)
        model.up()
        XCTAssertEqual(model.current?.files, 1)
        model.back()
        XCTAssertEqual(model.focus, ["folder"])
        model.query = ""
        XCTAssertEqual(model.current?.logical, 2)
        model.forward()
        XCTAssertEqual(model.current?.logical, 3)
        model.tag(["folder"], .green)
        model.query = ":green"
        try await ready(model)
        XCTAssertEqual(model.current?.logical, 2)
        model.clearTags()
        try await ready(model)
        XCTAssertEqual(model.current?.files, 0)
    }

    @MainActor
    func testNewScanSupersedesOldResults() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sub = dir.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try Data([1,2,3]).write(to: dir.appendingPathComponent("one"))
        let model = Session()
        model.scan(dir)
        model.scan(sub)
        try await ready(model)
        XCTAssertEqual(model.current?.name, "sub")
        XCTAssertEqual(model.current?.files, 0)
        model.scan(dir)
        model.home()
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertNil(model.root)
        XCTAssertNil(model.report)
    }
}
