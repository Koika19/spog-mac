// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpogMac",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "SpogMacCore", targets: ["SpogMacCore"]),
        .executable(name: "SpogMacApp", targets: ["SpogMacApp"]),
    ],
    targets: [
        .target(name: "SpogMacCore"),
        .executableTarget(
            name: "SpogMacApp",
            dependencies: ["SpogMacCore"]
        ),
        .testTarget(name: "SpogMacCoreTests", dependencies: ["SpogMacCore"]),
    ]
)
