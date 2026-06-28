// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LamyneeBooking",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "LamyneeBooking",
            targets: ["LamyneeBooking"]
        ),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "LamyneeBooking",
            dependencies: [],
            path: "LamyneeBooking",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
