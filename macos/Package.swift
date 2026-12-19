// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MetaFlow",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "MetaFlow", path: "Sources/MetaFlow")
    ]
)
