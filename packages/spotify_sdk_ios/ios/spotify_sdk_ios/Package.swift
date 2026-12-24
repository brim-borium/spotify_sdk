// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "spotify_sdk_ios",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "spotify-sdk-ios", targets: ["spotify_sdk_ios"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "spotify_sdk_ios",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                "SpotifyiOS"
            ],
            path: "Classes"
        ),
        .binaryTarget(
            name: "SpotifyiOS",
            path: "ios-sdk/SpotifyiOS.xcframework"
        ),
        .testTarget(
            name: "spotify_sdk_iosTests",
            dependencies: ["spotify_sdk_ios"],
            path: "Tests"
        )
    ]
)
