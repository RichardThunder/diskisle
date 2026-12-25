// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpaceSniffer",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "SpaceSniffer", targets: ["SpaceSniffer"])],
    targets: [
        .target(name: "DiskWalk"),
        .target(name: "DiskCore", dependencies: ["DiskWalk"]),
        .executableTarget(name: "SpaceSniffer", dependencies: ["DiskCore"]),
        .testTarget(name: "DiskCoreTests", dependencies: ["DiskCore"]),
        .testTarget(name: "SpaceSnifferTests", dependencies: ["SpaceSniffer", "DiskCore"])
    ]
)
