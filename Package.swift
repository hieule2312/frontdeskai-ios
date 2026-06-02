// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LamyneeBooking",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "LamyneeBooking",
            targets: ["LamyneeBooking"]
        ),
    ],
    dependencies: [
        // Official Supabase Swift SDK
        .package(url: "https://github.com/supabase-community/supabase-swift.git", from: "2.22.0")
    ],
    targets: [
        .target(
            name: "LamyneeBooking",
            dependencies: [
                .product(name: "Supabase", package: "supabase-swift")
            ],
            path: "LamyneeBooking"
        )
    ]
)
