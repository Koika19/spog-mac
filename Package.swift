// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpogMac",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "SpogMacCore", targets: ["SpogMacCore"]),
    ],
    targets: [
        .target(name: "SpogMacCore"),
        .testTarget(name: "SpogMacCoreTests", dependencies: ["SpogMacCore"]),
    ]
)
