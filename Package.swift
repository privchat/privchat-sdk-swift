// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "PrivchatSDK",
    platforms: [
        .iOS(.v13),   // Swift 5.9 支持到 iOS 12+，此处取 13 便于接入方兼容
        .macOS(.v13),
    ],
    products: [
        .library(name: "PrivchatSDK", targets: ["PrivchatSDK"]),
    ],
    targets: [
        .binaryTarget(
            name: "PrivchatFFI",
            path: "generated/PrivchatFFI.xcframework"
        ),
        .target(
            name: "PrivchatSDK",
            dependencies: ["PrivchatFFI"],
            path: "Sources/PrivchatSDK"
        ),
    ]
)
