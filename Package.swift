// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpogMac",
    defaultLocalization: "ru",
    platforms: [.macOS(.v11)],
    products: [
        .executable(name: "SpogMac", targets: ["SpogMac"])
    ],
    targets: [
        .target(name: "PlannerCore"),
        .executableTarget(
            name: "SpogMac",
            dependencies: ["PlannerCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "PlannerCoreTests", dependencies: ["PlannerCore"])
    ]
)
