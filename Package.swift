// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CoolDependencyManager",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(
            name: "CoolDependencyManager",
            targets: ["CoolDependencyManager"]
        ),
    ],
    targets: [
        .target(name: "CoolDependencyManager"),
        .testTarget(
            name: "CoolDependencyManagerTests",
            dependencies: ["CoolDependencyManager"]
        ),
    ]
)
