import Foundation
import Testing
@testable import BunchouCore

private enum SchemaTestSupport {
    static let repoRoot: URL = {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
            dir.deleteLastPathComponent()
        }
        return dir.deletingLastPathComponent()
    }()

    static let shippedArticle = repoRoot.appendingPathComponent("Sources/BunchouCore/DocumentClasses/article.json")
    static let exampleStyles = repoRoot.appendingPathComponent("examples/styles", isDirectory: true)

    static func minimalClass(name: String, extra: String = "") -> String {
        """
        {
          "canonicalName": "\(name)",
          "paper": "A4",
          "pageWidthPt": 595.28,
          "pageHeightPt": 841.89,
          "defaultColumns": 1,
          "marginTopMM": 25,
          "marginBottomMM": 25,
          "marginLeftMM": 25,
          "marginRightMM": 25,
          "columnGapMM": 7,
          "body": { "fontSize": 10.5, "lineHeight": 16.5, "captionSize": 9, "abstractSize": 9, "abstractLeading": 12, "referenceSize": 9 },
          "frontMatter": "article",
          "heading": "none",
          "theoremNumbering": "sequential",
          "displayMathIndented": false,
          "referenceBracket": false\(extra)
        }
        """
    }

    static func writeClass(_ json: String, file: String, in dir: URL) throws {
        try json.write(to: dir.appendingPathComponent(file), atomically: true, encoding: .utf8)
    }

    static func loadError(json: String, file: String) throws -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try writeClass(json, file: file, in: dir)
        do {
            _ = try StyleCatalog.load(extraDirectories: [dir])
            return ""
        } catch {
            return String(describing: error)
        }
    }

    static func bunchouBinary() -> String {
        let debug = repoRoot.appendingPathComponent(".build/debug/bunchou")
        let release = repoRoot.appendingPathComponent(".build/release/bunchou")
        let existing = [debug, release].filter { FileManager.default.fileExists(atPath: $0.path) }
        if let newest = existing.max(by: {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return a < b
        }) {
            return newest.path
        }
        return debug.path
    }
}

@Test func shippedArticleAndExampleStylesLoad() throws {
    let bundled = try StyleCatalog.load()
    #expect(bundled.bundle(named: "article") != nil)
    let examples = try StyleCatalog.load(extraDirectories: [SchemaTestSupport.exampleStyles])
    let names = [
        "article-1col-vertical", "article-2col-compact", "article-2col-tight-journal",
        "article-2col-tight", "article-2col", "article-sugaku", "folio-twoside-test",
        "letter", "page-ref-band-test", "running-mark-twoside-test", "spread-band-test",
    ]
    for name in names {
        #expect(examples.bundle(named: name) != nil, "missing \(name)")
    }
}

@Test func unknownTopLevelKeyFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(name: "unknown-top", extra: ",\n  \"notAClassKey\": true")
    let text = try SchemaTestSupport.loadError(json: json, file: "unknown-top.json")
    #expect(text.contains("unknown-top.json"))
    #expect(text.contains("notAClassKey"))
    #expect(!text.contains("unknown style"))
}

@Test func nestedUnknownKeyFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(
        name: "unknown-nested",
        extra: ",\n  \"body\": { \"fontSize\": 10.5, \"lineHeight\": 16.5, \"captionSize\": 9, \"abstractSize\": 9, \"abstractLeading\": 12, \"referenceSize\": 9, \"mystery\": 1 }"
    )
    let text = try SchemaTestSupport.loadError(json: json, file: "unknown-nested.json")
    #expect(text.contains("unknown-nested.json"))
    #expect(text.contains("mystery"))
}

@Test func compositionOpsFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(name: "ops", extra: ",\n  \"compositionOps\": {}")
    let text = try SchemaTestSupport.loadError(json: json, file: "ops.json")
    #expect(text.contains("ops.json"))
    #expect(text.contains("compositionOps"))
}

@Test func unknownHeadingPresetFailsLoad() throws {
    var json = SchemaTestSupport.minimalClass(name: "bad-heading")
    json = json.replacingOccurrences(of: "\"heading\": \"none\"", with: "\"heading\": \"fancy\"")
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-heading.json")
    #expect(text.contains("bad-heading.json"))
    #expect(text.contains("heading"))
    #expect(text.contains("fancy"))
}

@Test func unknownTheoremPresetFailsLoad() throws {
    var json = SchemaTestSupport.minimalClass(name: "bad-theorem")
    json = json.replacingOccurrences(of: "\"theoremNumbering\": \"sequential\"", with: "\"theoremNumbering\": \"chapter\"")
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-theorem.json")
    #expect(text.contains("bad-theorem.json"))
    #expect(text.contains("theoremNumbering"))
    #expect(text.contains("chapter"))
}

@Test func unknownFrontMatterNameFailsLoad() throws {
    var json = SchemaTestSupport.minimalClass(name: "bad-front")
    json = json.replacingOccurrences(of: "\"frontMatter\": \"article\"", with: "\"frontMatter\": \"memo\"")
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-front.json")
    #expect(text.contains("bad-front.json"))
    #expect(text.contains("frontMatter"))
    #expect(text.contains("memo"))
}

@Test func unknownBindingFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(
        name: "bad-binding",
        extra: ",\n  \"pageStyle\": { \"binding\": \"sideways\" }"
    )
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-binding.json")
    #expect(text.contains("bad-binding.json"))
    #expect(text.contains("binding"))
    #expect(text.contains("sideways"))
}

@Test func unknownSlotFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(
        name: "bad-slot",
        extra: ",\n  \"pageStyle\": { \"slots\": { \"top-left-odd\": { \"fontSizePt\": 9 } } }"
    )
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-slot.json")
    #expect(text.contains("bad-slot.json"))
    #expect(text.contains("top-left-odd"))
}

@Test func unknownMasterFailsLoad() throws {
    let json = SchemaTestSupport.minimalClass(
        name: "bad-master",
        extra: ",\n  \"pageStyle\": { \"pageMasters\": { \"spread\": { \"slots\": {} } } }"
    )
    let text = try SchemaTestSupport.loadError(json: json, file: "bad-master.json")
    #expect(text.contains("bad-master.json"))
    #expect(text.contains("spread"))
}

@Test func unknownKnownKeyValuesFailLoad() throws {
    let cases: [(String, String, String)] = [
        ("bad-ref", ",\n  \"composition\": { \"referenceList\": \"roman\" }", "referenceList"),
        ("bad-math", ",\n  \"composition\": { \"displayMath\": \"left\" }", "displayMath"),
        ("bad-progress", ",\n  \"blockProgression\": \"diagonal\"", "blockProgression"),
        ("bad-align", ",\n  \"pageStyle\": { \"slots\": { \"top-left\": { \"align\": \"justify\" } } }", "align"),
        ("bad-role", ",\n  \"pageStyle\": { \"slots\": { \"top-left\": { \"role\": \"comic\" } } }", "role"),
        ("bad-caption", ",\n  \"floats\": { \"figureCaption\": \"beside\" }", "figureCaption"),
        ("bad-place", ",\n  \"notes\": { \"endnote\": { \"placement\": \"margin\" } }", "placement"),
        ("bad-scope", ",\n  \"pageStyle\": { \"slots\": { \"top-right\": { \"source\": { \"kind\": \"folio\", \"scope\": \"chapter\" } } } }", "scope"),
    ]
    for (name, extra, key) in cases {
        let json = SchemaTestSupport.minimalClass(name: name, extra: extra)
        let text = try SchemaTestSupport.loadError(json: json, file: "\(name).json")
        #expect(text.contains("\(name).json"), "\(name) diagnostic missing filename: \(text)")
        #expect(text.contains(key), "\(name) diagnostic missing key \(key): \(text)")
        #expect(!text.contains("unknown style"))
    }
}

@Test func measurementAndAnnotationKeysStayAllowed() throws {
    let json = SchemaTestSupport.minimalClass(
        name: "annotated",
        extra: """
        ,
          "policy": { "pageGeometry": "submission-trim-only" },
          "contract": { "pageCountGuide": "two_pages", "printedPageGuide": "26 x 49 x 2 columns", "spanningTableTop": "out_of_scope" },
          "measurement": { "charsPerLineAtDefaultMargins": 43, "referenceCharsPerLine": 45, "linesPerColumnAtDefaultMargins": 38, "profile": "sugaku-reference" }
        """
    )
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try SchemaTestSupport.writeClass(json, file: "annotated.json", in: dir)
    let catalog = try StyleCatalog.load(extraDirectories: [dir])
    #expect(catalog.bundle(named: "annotated") != nil)
}

@Test func catalogLoadThrowsAndDoesNotSkipBadFile() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try SchemaTestSupport.writeClass(
        SchemaTestSupport.minimalClass(name: "good-neighbor"),
        file: "good-neighbor.json",
        in: dir
    )
    try SchemaTestSupport.writeClass(
        SchemaTestSupport.minimalClass(name: "bad-neighbor", extra: ",\n  \"oops\": 1"),
        file: "bad-neighbor.json",
        in: dir
    )
    do {
        _ = try StyleCatalog.load(extraDirectories: [dir])
        Issue.record("catalog skipped the bad neighbor file")
    } catch {
        let text = String(describing: error)
        #expect(text.contains("bad-neighbor.json"))
        #expect(text.contains("oops"))
        #expect(!text.contains("unknown style"))
    }
    do {
        let styles = try StyleCatalog.load(extraDirectories: [dir])
        var ms = try Parser.parse(
            StyleTestSupport.manuscript(profile: "good-neighbor", title: "題", abstract: nil, body: "本文"),
            styles: styles
        )
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil, styles: styles)
        Issue.record("parse/resolve skipped the bad neighbor file")
    } catch {
        let text = String(describing: error)
        #expect(text.contains("bad-neighbor.json"))
        #expect(text.contains("oops"))
        #expect(!text.contains("unknown style"))
    }
}

@Test func unknownStyleNameStillReportsUnknownStyle() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(profile: "not-a-real-class", title: "例", abstract: nil, body: "本文")
    do {
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        Issue.record("unknown style resolved")
    } catch {
        #expect(String(describing: error).contains("unknown style"))
    }
}

@Test func badClassJSONCLIExitsNonZeroAndWritesNoPDF() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try SchemaTestSupport.writeClass(
        SchemaTestSupport.minimalClass(name: "cli-bad", extra: ",\n  \"compositionOps\": {}"),
        file: "cli-bad.json",
        in: dir
    )
    let manuscript = dir.appendingPathComponent("cli-bad.bch")
    try StyleTestSupport.manuscript(profile: "article", title: "題", abstract: nil, body: "本文")
        .write(to: manuscript, atomically: true, encoding: .utf8)
    let pdf = dir.appendingPathComponent("cli-bad.pdf")
    try Data("leftover".utf8).write(to: pdf)
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: SchemaTestSupport.bunchouBinary())
    proc.currentDirectoryURL = SchemaTestSupport.repoRoot
    proc.arguments = [manuscript.path, "--style-path", dir.path, "-o", pdf.path]
    let err = Pipe()
    proc.standardError = err
    proc.standardOutput = Pipe()
    try proc.run()
    proc.waitUntilExit()
    let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    #expect(proc.terminationStatus != 0)
    #expect(stderr.contains("cli-bad.json"))
    #expect(stderr.contains("compositionOps"))
    #expect(!stderr.contains("unknown style"))
    #expect(!FileManager.default.fileExists(atPath: pdf.path))
}

@Test func journalExampleStillWritesPDF() throws {
    let pdf = FileManager.default.temporaryDirectory.appendingPathComponent("journal-\(UUID().uuidString).pdf")
    defer { try? FileManager.default.removeItem(at: pdf) }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: SchemaTestSupport.bunchouBinary())
    proc.currentDirectoryURL = SchemaTestSupport.repoRoot
    proc.arguments = [
        SchemaTestSupport.repoRoot.appendingPathComponent("examples/coverage-journal-tight.bch").path,
        "--style-path", SchemaTestSupport.exampleStyles.path,
        "-o", pdf.path,
    ]
    let err = Pipe()
    proc.standardError = err
    proc.standardOutput = Pipe()
    try proc.run()
    proc.waitUntilExit()
    let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    #expect(proc.terminationStatus == 0, "journal CLI failed: \(stderr)")
    #expect(FileManager.default.fileExists(atPath: pdf.path))
}
