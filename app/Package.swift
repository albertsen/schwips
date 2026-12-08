// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Schwips",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [
        .library(name: "SchwipsCore", targets: ["SchwipsCore"]),
        .executable(name: "schwips", targets: ["Schwips"]),
        .executable(name: "schwips-mcp", targets: ["SchwipsMCP"]),
    ],
    targets: [
        // Display-free core: model, store, operations, import, agent tools and pure logic.
        .target(
            name: "SchwipsCore",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        // The Mac app. Every declaration is @MainActor by default.
        .executableTarget(
            name: "Schwips",
            dependencies: ["SchwipsCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .defaultIsolation(MainActor.self),
            ]
        ),
        // The MCP server agents start, bundled inside Schwips.app.
        .executableTarget(
            name: "SchwipsMCP",
            dependencies: ["SchwipsCore"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "SchwipsCoreTests",
            dependencies: ["SchwipsCore"],
            // The fixtures are read through #filePath, not as package resources.
            exclude: ["Fixtures"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
