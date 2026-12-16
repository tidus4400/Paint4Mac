// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Paint4Mac",
    platforms: [.macOS(.v11)],
    products: [.executable(name: "Paint4Mac", targets: ["Paint4Mac"])],
    targets: [
        .target(name: "PaintCore"),
        .executableTarget(name: "Paint4Mac", dependencies: ["PaintCore"]),
        .testTarget(name: "PaintCoreTests", dependencies: ["PaintCore"]),
        .testTarget(name: "Paint4MacTests", dependencies: ["Paint4Mac", "PaintCore"])
    ]
)
