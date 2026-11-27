// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DockDog",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "DockDog", targets: ["DockDog"])
    ],
    targets: [
        .executableTarget(
            name: "DockDog",
            path: "Sources/DockDog",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit")
            ]
        )
    ]
)
