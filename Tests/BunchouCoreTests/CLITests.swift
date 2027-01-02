import Foundation
import Testing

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

private struct CLIResult {
    var status: Int32
    var stdout: String
    var stderr: String
}

private func runCLI(
    arguments: [String],
    currentDirectory: URL? = nil,
    executable: String? = nil
) throws -> CLIResult {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: executable ?? bunchouBinary())
    proc.arguments = arguments
    proc.currentDirectoryURL = currentDirectory ?? repoRoot()
    let out = Pipe()
    let err = Pipe()
    proc.standardOutput = out
    proc.standardError = err
    try proc.run()
    proc.waitUntilExit()
    return CLIResult(
        status: proc.terminationStatus,
        stdout: String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "",
        stderr: String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    )
}

@Test func helpWritesUsageToStdoutAndExitsZero() throws {
    let result = try runCLI(arguments: ["--help"])
    #expect(result.status == 0)
    #expect(result.stderr.isEmpty)
    #expect(result.stdout.contains("usage: bunchou manuscript.bch"))
    #expect(result.stdout.contains("--paper"))
    #expect(result.stdout.contains("--version"))
}

@Test func versionWritesNameAndVersionToStdout() throws {
    let result = try runCLI(arguments: ["--version"])
    #expect(result.status == 0)
    #expect(result.stderr.isEmpty)
    #expect(result.stdout == "bunchou 0.1.0\n")
}

@Test func missingManuscriptReportsReadableEnglishError() throws {
    let missing = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-\(UUID().uuidString).bch")
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-missing-\(UUID().uuidString).pdf")
    defer { try? FileManager.default.removeItem(at: pdf) }
    let result = try runCLI(arguments: [missing.path, "-o", pdf.path])
    #expect(result.status == 1)
    #expect(result.stderr.contains("cannot read manuscript"))
    #expect(result.stderr.contains("no such file"))
    #expect(!result.stderr.contains("NSCocoaErrorDomain"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}

@Test func invalidMarginValueIsRejected() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-margin-\(UUID().uuidString).bch")
    try "---\ntitle: t\n---\nHello\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-margin-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(arguments: [manuscript.path, "--margin-top", "foo", "-o", pdf.path])
    #expect(result.status == 2)
    #expect(result.stderr.contains("--margin-top needs a non-negative number"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}

@Test func invalidColumnsValueIsRejected() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-columns-\(UUID().uuidString).bch")
    try "---\ntitle: t\n---\nHello\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-columns-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(arguments: [manuscript.path, "--columns", "foo", "-o", pdf.path])
    #expect(result.status == 2)
    #expect(result.stderr.contains("--columns needs an integer of 1 or more"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}

@Test func parseErrorIsEnglish() throws {
    let manuscript = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-front-\(UUID().uuidString).bch")
    try "not yaml\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-bad-front-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try runCLI(arguments: [manuscript.path, "-o", pdf.path])
    #expect(result.status == 1)
    #expect(result.stderr.contains("manuscript must start with YAML front matter ---"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}

@Test func missingFontsNameTheFontsDirectory() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("bunchou-no-fonts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let binary = dir.appendingPathComponent("bunchou")
    try FileManager.default.copyItem(at: URL(fileURLWithPath: bunchouBinary()), to: binary)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
    let manuscript = dir.appendingPathComponent("t.bch")
    try "---\ntitle: t\n---\nHello\n".write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = dir.appendingPathComponent("t.pdf")
    let result = try runCLI(
        arguments: [manuscript.path, "-o", pdf.path],
        currentDirectory: dir,
        executable: binary.path
    )
    #expect(result.status == 1)
    #expect(result.stderr.contains("font not found"))
    #expect(result.stderr.contains("fonts/"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}
