// swift-tools-version: 6.2
// Copyright 2026 Kaizōsha. Developed by Kaizō Konpaku.

import PackageDescription

let package = Package(
    name: "InterfaceKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "InterfaceKit", targets: ["InterfaceKit"])
    ],
    targets: [
        .target(
            name: "InterfaceKit",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "InterfaceKitTests",
            dependencies: ["InterfaceKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
