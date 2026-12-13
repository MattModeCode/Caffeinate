// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Caffeinate",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Caffeinate"),
        .testTarget(name: "CaffeinateTests", dependencies: ["Caffeinate"])
    ]
)
