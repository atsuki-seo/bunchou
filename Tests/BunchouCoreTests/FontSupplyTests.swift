import Foundation
import Testing
@testable import BunchouCore

private let pinnedJpSerifSHA = "2c9a12dbd4f2408c4610c7ee84a108b62d7236c3775baed618c64d9cb44b2f04"
private let pinnedJpSansSHA = "dff723ba59d57d136764a04b9b2d03205544f7cd785a711442d6d2d085ac5073"

private func repoRoot() -> URL {
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
        dir.deleteLastPathComponent()
    }
    return dir.deletingLastPathComponent()
}

private func bunchouBinary() -> String {
    let repo = repoRoot()
    let release = repo.appendingPathComponent(".build/release/bunchou")
    let debug = repo.appendingPathComponent(".build/debug/bunchou")
    if FileManager.default.fileExists(atPath: release.path) { return release.path }
    return debug.path
}

private func runCLI(
    arguments: [String],
    bwrapPrefix: [String] = []
) throws -> (status: Int32, stderr: String) {
    let proc = Process()
    if bwrapPrefix.isEmpty {
        proc.executableURL = URL(fileURLWithPath: bunchouBinary())
        proc.arguments = arguments
    } else {
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/bwrap")
        proc.arguments = bwrapPrefix + [bunchouBinary()] + arguments
    }
    proc.currentDirectoryURL = repoRoot()
    let err = Pipe()
    proc.standardError = err
    proc.standardOutput = Pipe()
    try proc.run()
    proc.waitUntilExit()
    let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return (proc.terminationStatus, stderr)
}

@Test func defaultSetResolvesPinnedNotoFaces() throws {
    let set = try #require(FontLocator.defaultSet())
    #expect(set.faces.count == FontRole.allCases.count)
    #expect(set.face(.jpSerif)?.family == "Noto Serif JP")
    #expect(set.face(.jpSerif)?.sha256 == pinnedJpSerifSHA)
    #expect(set.face(.jpSans)?.family == "Noto Sans JP")
    #expect(set.face(.jpSans)?.sha256 == pinnedJpSansSHA)
    #expect(set.face(.latinRoman)?.family == "Latin Modern Roman")
    #expect(set.face(.math)?.family == "Latin Modern Math")
    #expect(set.face(.mono)?.family == "Latin Modern Mono")
    #expect(set.face(.jpSerif)?.path.hasPrefix("/") == true)
}

@Test func cjkSerifIsNotAcceptedAsJpSerif() throws {
    let ttc = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Regular.ttc"
    #expect(FileManager.default.fileExists(atPath: ttc))
    let repo = repoRoot()
    let fonts = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-fonts-cjk-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
    for name in [
        "NotoSansJP-Regular.otf",
        "lmroman10-regular.otf", "lmroman10-italic.otf", "lmroman10-bold.otf",
        "lmmono10-regular.otf", "latinmodern-math.otf",
    ] {
        try FileManager.default.copyItem(
            at: repo.appendingPathComponent("fonts/\(name)"),
            to: fonts.appendingPathComponent(name)
        )
    }
    try FileManager.default.copyItem(
        at: URL(fileURLWithPath: ttc),
        to: fonts.appendingPathComponent("NotoSerifJP-Regular.otf")
    )
    defer { try? FileManager.default.removeItem(at: fonts) }
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-cjk-fonts-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-cjk-fonts-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(
        arguments: [manuscript.path, "-o", pdf.path],
        bwrapPrefix: [
            "--dev-bind", "/", "/",
            "--bind", fonts.path, repo.appendingPathComponent("fonts").path,
        ]
    )
    #expect(result.status != 0)
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
    #expect(result.stderr.contains("jpSerif"))
    #expect(result.stderr.contains("fonts/"))
}

@Test func liberationIsNotAcceptedAsLatinRoman() throws {
    let set = try #require(FontLocator.defaultSet())
    #expect(set.face(.latinRoman)?.family != "Liberation Serif")
    #expect(set.path(.latinRoman)?.contains("liberation") != true)
}

@Test func dumpLayoutRecordsFontIdentity() throws {
    let repo = repoRoot()
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-font-id-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-font-id-\(UUID().uuidString).pdf")
    let dump = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-font-id-\(UUID().uuidString).json")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
        try? FileManager.default.removeItem(at: dump)
    }
    let result = try runCLI(arguments: [
        manuscript.path, "-o", pdf.path, "--dump-layout", dump.path,
    ])
    #expect(result.status == 0)
    #expect(FileManager.default.fileExists(atPath: pdf.path))
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: dump)) as? [String: Any]
    let fonts = try #require(json?["fonts"] as? [String: [String: Any]])
    let jp = try #require(fonts["jpSerif"])
    #expect(jp["sha256"] as? String == pinnedJpSerifSHA)
    #expect(jp["family"] as? String == "Noto Serif JP")
    #expect(jp["faceIndex"] as? Int == 0)
    #expect((jp["path"] as? String)?.isEmpty == false)
    #expect(fonts["math"]?["family"] as? String == "Latin Modern Math")
    _ = repo
}

@Test func missingJpSansWritesNoPDF() throws {
    let repo = repoRoot()
    let fonts = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-fonts-sans-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
    for name in [
        "NotoSerifJP-Regular.otf",
        "lmroman10-regular.otf", "lmroman10-italic.otf", "lmroman10-bold.otf",
        "lmmono10-regular.otf", "latinmodern-math.otf",
    ] {
        try FileManager.default.copyItem(
            at: repo.appendingPathComponent("fonts/\(name)"),
            to: fonts.appendingPathComponent(name)
        )
    }
    defer { try? FileManager.default.removeItem(at: fonts) }
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-sans-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-sans-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(
        arguments: [manuscript.path, "-o", pdf.path],
        bwrapPrefix: [
            "--dev-bind", "/", "/",
            "--bind", fonts.path, repo.appendingPathComponent("fonts").path,
        ]
    )
    #expect(result.status != 0)
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
    #expect(result.stderr.contains("jpSans"))
}

@Test func missingMathWritesNoPDF() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-math-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-math-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let repo = repoRoot()
    let fonts = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-fonts-math-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
    for name in [
        "NotoSerifJP-Regular.otf", "NotoSansJP-Regular.otf",
        "lmroman10-regular.otf", "lmroman10-italic.otf", "lmroman10-bold.otf",
        "lmmono10-regular.otf",
    ] {
        try FileManager.default.copyItem(
            at: repo.appendingPathComponent("fonts/\(name)"),
            to: fonts.appendingPathComponent(name)
        )
    }
    defer { try? FileManager.default.removeItem(at: fonts) }
    let result = try runCLI(
        arguments: [manuscript.path, "-o", pdf.path],
        bwrapPrefix: [
            "--dev-bind", "/", "/",
            "--bind", fonts.path, repo.appendingPathComponent("fonts").path,
        ]
    )
    #expect(result.status != 0)
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
    #expect(result.stderr.contains("math"))
}

@Test func hiddenTeXLiveStillTypesetsWhenCheckoutFontsArePresent() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-hidetex-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-hidetex-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    var prefix = ["--dev-bind", "/", "/"]
    let texLM = "/usr/share/texmf-dist/fonts/opentype/public/lm"
    let texMath = "/usr/share/texmf-dist/fonts/opentype/public/lm-math"
    if FileManager.default.fileExists(atPath: texLM) {
        prefix += ["--tmpfs", texLM]
    }
    if FileManager.default.fileExists(atPath: texMath) {
        prefix += ["--tmpfs", texMath]
    }
    let result = try runCLI(
        arguments: [manuscript.path, "-o", pdf.path],
        bwrapPrefix: prefix
    )
    #expect(result.status == 0)
    #expect(FileManager.default.fileExists(atPath: pdf.path))
}

@Test func fontFlagIsRejected() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-font-flag-\(UUID().uuidString).bch")
    try "---\ntitle: t\nabstract: a\n---\n本文\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-font-flag-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(arguments: [
        manuscript.path,
        "--font", repoRoot().appendingPathComponent("fonts/NotoSerifJP-Regular.otf").path,
        "-o", pdf.path,
    ])
    #expect(result.status == 2)
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}
