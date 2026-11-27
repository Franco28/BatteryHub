// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BatteryHubCore",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    targets: [
        .target(name: "BatteryHubCore", path: "Shared", linkerSettings: [.linkedFramework("CryptoKit")]),
        .testTarget(name: "BatteryHubCoreTests", dependencies: ["BatteryHubCore"], path: "Tests/BatteryHubCoreTests")
    ]
)
