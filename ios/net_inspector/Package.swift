// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "net_inspector",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "net-inspector",
            targets: ["net_inspector"]
        )
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "net_inspector",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: []
        )
    ]
)
