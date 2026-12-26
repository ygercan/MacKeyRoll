// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacKeyRoll",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "MacKeyRollCore",
            targets: ["MacKeyRollCore"]
        ),
        .executable(
            name: "MacKeyRoll",
            targets: ["MacKeyRoll"]
        )
    ],
    targets: [
        .target(
            name: "MacKeyRollCore",
            path: "Sources/MacKeyRollCore"
        ),
        .executableTarget(
            name: "MacKeyRoll",
            dependencies: ["MacKeyRollCore"],
            path: "Sources/MacKeyRoll",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "MacKeyRollCoreTests",
            dependencies: ["MacKeyRollCore"],
            path: "Tests/MacKeyRollCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
