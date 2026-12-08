// swift-tools-version: 5.9
// The rules of AMS Walk Through: what a step, a list and the week grid are, how a walk-through runs
// (open an app, come back, the step ticks itself), how two copies of the file become one, and how the
// month view reads the days. No screens here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.
import PackageDescription

let package = Package(
    name: "WalkCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "WalkCore", targets: ["WalkCore"])],
    targets: [
        .target(name: "WalkCore"),
        .testTarget(name: "WalkCoreTests", dependencies: ["WalkCore"]),
    ]
)
