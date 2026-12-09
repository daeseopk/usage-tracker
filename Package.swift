// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "UsageTracker",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "UsageTracker", targets: ["UsageTracker"]),
    ],
    targets: [
        // Pure log parsing / pricing / aggregation. No UI, fully unit-tested.
        .target(name: "UsageCore"),
        // SwiftUI menu bar app.
        .executableTarget(name: "UsageTracker", dependencies: ["UsageCore"]),
        .testTarget(name: "UsageCoreTests", dependencies: ["UsageCore"]),
    ]
)
