// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TikZOracleProbe",
    dependencies: [
        .package(path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "TikZOracleProbe",
            dependencies: [
                .product(name: "BunchouCore", package: "bunchou"),
            ],
            swiftSettings: [
                .unsafeFlags(["-enable-testing"]),
            ]
        ),
    ]
)
