// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DiskIsle",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "DiskIsle", targets: ["DiskIsle"])],
    targets: [
        .target(name: "DiskWalk"),
        .target(name: "DiskCore", dependencies: ["DiskWalk"]),
        .executableTarget(name: "DiskIsle", dependencies: ["DiskCore"]),
        .testTarget(name: "DiskCoreTests", dependencies: ["DiskCore"]),
        .testTarget(name: "DiskIsleTests", dependencies: ["DiskIsle", "DiskCore"])
    ]
)
