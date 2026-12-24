// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SoriCore",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "SoriCore", targets: ["SoriCore"]),
    ],
    targets: [
        .target(name: "SoriCore"),
        .testTarget(name: "SoriCoreTests", dependencies: ["SoriCore"]),
    ]
)
