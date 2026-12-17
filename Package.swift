// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RatioWindows",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure sizing math, no AppKit. Shared by the app and the self-test.
        .target(name: "RatioCore"),
        // The menu bar app.
        .executableTarget(name: "RatioWindows", dependencies: ["RatioCore"]),
        // `swift run ratio-selftest` checks the sizing math without needing Xcode's test runner.
        .executableTarget(name: "ratio-selftest", dependencies: ["RatioCore"]),
    ]
)
