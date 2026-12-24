// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SoriUI",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "SoriUI", targets: ["SoriUI"]),
    ],
    targets: [
        .target(name: "SoriUI", resources: [.process("Ring.metal")]),
        .testTarget(name: "SoriUITests", dependencies: ["SoriUI"]),
    ]
)
