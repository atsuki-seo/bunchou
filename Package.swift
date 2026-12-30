// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Bunchou",
    products: [
        .executable(name: "bunchou", targets: ["bunchou"]),
        .executable(name: "bunchou-check", targets: ["BunchouCheck"]),
        .library(name: "BunchouCore", targets: ["BunchouCore"]),
        .library(name: "BunchouPDF", targets: ["BunchouPDF"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", from: "5.0.0"),
    ],
    targets: [
        .target(
            name: "CFont",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags(["-I/usr/include/freetype2", "-I/usr/include/harfbuzz"]),
            ],
            linkerSettings: [
                .linkedLibrary("freetype"),
                .linkedLibrary("harfbuzz"),
            ]
        ),
        .target(
            name: "BunchouCore",
            dependencies: ["CFont", .product(name: "Yams", package: "Yams")],
            resources: [
                .copy("DocumentClasses"),
                .copy("FrontMatterLayouts"),
                .copy("CompositionPresets"),
                .copy("HyphenPatterns"),
            ]
        ),
        .target(
            name: "BunchouPDF",
            dependencies: ["BunchouCore"]
        ),
        .executableTarget(
            name: "bunchou",
            dependencies: ["BunchouCore", "BunchouPDF"]
        ),
        .executableTarget(
            name: "BunchouCheck",
            dependencies: ["BunchouCore"]
        ),
        .testTarget(
            name: "BunchouCoreTests",
            dependencies: ["BunchouCore", "BunchouPDF"]
        ),
    ]
)
