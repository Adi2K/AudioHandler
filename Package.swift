// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AudioHandler",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "AudioHandler",
            targets: ["AudioHandler"]
        ),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "AudioHandler",
            dependencies: [],
            swiftSettings: [
                .define("SWIFT_PACKAGE")
            ]
        ),
        .testTarget(
            name: "AudioHandlerTests",
            dependencies: ["AudioHandler"]
        ),
    ]
)