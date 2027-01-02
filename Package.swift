// swift-tools-version: 6.0
import Foundation
import PackageDescription

func env(_ name: String) -> String? {
    let value = ProcessInfo.processInfo.environment[name]
    guard let value, !value.isEmpty else { return nil }
    return value
}

func pkgConfig(_ args: [String]) -> [String] {
    let proc = Process()
    #if os(Windows)
    proc.executableURL = URL(fileURLWithPath: "C:\\Windows\\System32\\cmd.exe")
    proc.arguments = ["/c", "pkg-config"] + args
    #else
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    proc.arguments = ["pkg-config"] + args
    #endif
    let pipe = Pipe()
    proc.standardOutput = pipe
    proc.standardError = Pipe()
    do {
        try proc.run()
        proc.waitUntilExit()
    } catch {
        return []
    }
    guard proc.terminationStatus == 0 else { return [] }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    let text = String(data: data, encoding: .utf8) ?? ""
    return text.split{ $0.isWhitespace }.map(String.init).filter { !$0.isEmpty }
}

func prefixFlags() -> (c: [String], link: [String]) {
    guard let prefix = env("BUNCHOU_DEPS_PREFIX") else { return ([], []) }
    return (
        ["-I\(prefix)/include/freetype2", "-I\(prefix)/include/harfbuzz", "-I\(prefix)/include"],
        ["-L\(prefix)/lib", "-L\(prefix)/lib64"]
    )
}

func cfontCSettings() -> [CSetting] {
    var flags = prefixFlags().c
    if flags.isEmpty {
        flags = pkgConfig(["--cflags", "freetype2", "harfbuzz"])
    }
    if flags.isEmpty {
        #if os(Linux)
        flags = ["-I/usr/include/freetype2", "-I/usr/include/harfbuzz"]
        #elseif os(macOS)
        flags = ["-I/opt/homebrew/include/freetype2", "-I/opt/homebrew/include",
                 "-I/usr/local/include/freetype2", "-I/usr/local/include"]
        #elseif os(Windows)
        flags = ["-IC:/vcpkg/installed/x64-windows/include/freetype2",
                 "-IC:/vcpkg/installed/x64-windows/include",
                 "-IC:/vcpkg/installed/arm64-windows/include/freetype2",
                 "-IC:/vcpkg/installed/arm64-windows/include",
                 "-IC:/tools/vcpkg/installed/x64-windows/include/freetype2",
                 "-IC:/tools/vcpkg/installed/x64-windows/include",
                 "-IC:/tools/vcpkg/installed/arm64-windows/include/freetype2",
                 "-IC:/tools/vcpkg/installed/arm64-windows/include"]
        #endif
    }
    return flags.isEmpty ? [] : [.unsafeFlags(flags)]
}

func cfontLinkerSettings() -> [LinkerSetting] {
    var settings: [LinkerSetting] = [
        .linkedLibrary("freetype"),
        .linkedLibrary("harfbuzz"),
        .linkedLibrary("harfbuzz-subset"),
    ]
    #if os(Windows)
    settings.append(.linkedLibrary("libz"))
    #else
    settings.append(.linkedLibrary("z"))
    #endif
    let prefix = prefixFlags().link
    if !prefix.isEmpty {
        settings.append(.unsafeFlags(prefix))
        if env("BUNCHOU_STATIC_DEPS") == "1" {
            settings.append(.unsafeFlags(["-lfreetype", "-lharfbuzz-subset", "-lharfbuzz", "-lz"]))
        }
    } else {
        let flags = pkgConfig(["--libs", "freetype2", "harfbuzz", "harfbuzz-subset"])
        if !flags.isEmpty {
            settings.append(.unsafeFlags(flags))
        }
    }
    #if os(macOS)
    settings.append(.unsafeFlags(["-L/opt/homebrew/lib", "-L/usr/local/lib"]))
    #endif
    #if os(Windows)
    settings.append(.unsafeFlags([
        "-LC:/vcpkg/installed/x64-windows/lib",
        "-LC:/vcpkg/installed/arm64-windows/lib",
        "-LC:/tools/vcpkg/installed/x64-windows/lib",
        "-LC:/tools/vcpkg/installed/arm64-windows/lib",
    ]))
    #endif
    return settings
}

let package = Package(
    name: "Bunchou",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "bunchou", targets: ["bunchou"]),
        .executable(name: "bunchou-check", targets: ["BunchouCheck"]),
        .library(name: "BunchouCore", targets: ["BunchouCore"]),
        .library(name: "BunchouPDF", targets: ["BunchouPDF"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.2.2"),
    ],
    targets: [
        .target(
            name: "CFont",
            publicHeadersPath: "include",
            cSettings: cfontCSettings(),
            linkerSettings: cfontLinkerSettings()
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
