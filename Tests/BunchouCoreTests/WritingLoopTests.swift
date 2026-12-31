import Foundation
import Testing
@testable import BunchouCore
import BunchouPDF

private enum WritingLoopSupport {
    static let root: URL = {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
            dir.deleteLastPathComponent()
        }
        return dir.deletingLastPathComponent()
    }()

    static func binary() -> String {
        let debug = root.appendingPathComponent(".build/debug/bunchou")
        let release = root.appendingPathComponent(".build/release/bunchou")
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

    static func manuscript(_ body: String, title: String = "t") -> String {
        StyleTestSupport.manuscript(title: title, abstract: nil, body: body)
    }

    static func writeTemp(_ source: String, name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-\(name)-\(UUID().uuidString).bch")
        try source.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func runCLI(manuscript: URL, output: URL, dumpLayout: URL? = nil) throws -> (status: Int32, stderr: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binary())
        proc.currentDirectoryURL = root
        var arguments = [
            manuscript.path,
            "--style-path", root.appendingPathComponent("examples/styles").path,
            "-o", output.path,
        ]
        if let dumpLayout {
            arguments.append(contentsOf: ["--dump-layout", dumpLayout.path])
        }
        proc.arguments = arguments
        let err = Pipe()
        proc.standardError = err
        proc.standardOutput = Pipe()
        try proc.run()
        proc.waitUntilExit()
        let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return (proc.terminationStatus, stderr)
    }

    static func pdfText(_ url: URL) throws -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/pdftotext")
        proc.arguments = [url.path, "-"]
        let out = Pipe()
        proc.standardOutput = out
        proc.standardError = Pipe()
        try proc.run()
        proc.waitUntilExit()
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }

    static func dumpGlyphText(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let pages = json?["pages"] as? [[String: Any]] ?? []
        var text = ""
        for page in pages {
            let glyphs = page["glyphs"] as? [[String: Any]] ?? []
            for glyph in glyphs {
                if (glyph["invisible"] as? Bool) == true { continue }
                if (glyph["ruby"] as? Bool) == true { continue }
                text += glyph["text"] as? String ?? ""
            }
        }
        return text
    }

    static func layout(_ source: String) throws -> LayoutResult {
        StyleTestSupport.useReferenceStylesheets()
        var ms = try Parser.parse(source)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
            throw ParseError.message("fonts missing")
        }
        return try Typesetter.layout(ms, fonts: fonts)
    }

    static func glyphText(_ layout: LayoutResult) -> String {
        layout.pages.flatMap(\.glyphs).filter { !$0.invisible && !$0.ruby }.map(\.text).joined()
    }
}

@Test func unknownFenceIsParseError() throws {
    let src = WritingLoopSupport.manuscript("""
    ```python
    print(1)
    ```
    """)
    #expect(throws: ParseError.self) {
        try Parser.parse(src, path: "unknown-fence.bch")
    }
}

@Test func tripleEqualsHeadingIsParseError() throws {
    let src = WritingLoopSupport.manuscript("=== 深すぎる\n\n本文\n")
    #expect(throws: ParseError.self) {
        try Parser.parse(src, path: "heading.bch")
    }
}

@Test func parseErrorCarriesPathAndLine() throws {
    let src = """
    ---
    profile: article-2col-tight
    title: t
    ---
    === 深すぎる
    """
    do {
        _ = try Parser.parse(src, path: "manuscript.bch")
        Issue.record("expected parse error")
    } catch let error as ParseError {
        #expect(error.path == "manuscript.bch")
        #expect(error.line == 5)
        #expect(error.description.contains("manuscript.bch:5:"))
    }
}

@Test func missingFigurePathFailsLayout() throws {
    let src = WritingLoopSupport.manuscript("""
    ```bunchou-figure
    path: examples/figures/does-not-exist.pdf
    caption: 欠けた図
    ```
    """)
    #expect(throws: ParseError.self) {
        _ = try WritingLoopSupport.layout(src)
    }
}

@Test func figureWithoutPathOrDiagramFailsParse() throws {
    let src = WritingLoopSupport.manuscript("""
    ```bunchou-figure
    caption: 中身がない
    ```
    """)
    #expect(throws: ParseError.self) {
        try Parser.parse(src)
    }
}

@Test func unresolvedXrefFailsLayout() throws {
    let src = WritingLoopSupport.manuscript("本文で [@no:such] を参照する。\n")
    #expect(throws: ParseError.self) {
        _ = try WritingLoopSupport.layout(src)
    }
}

@Test func duplicateLabelFailsLayout() throws {
    let src = WritingLoopSupport.manuscript("""
    ```bunchou-figure
    path: examples/figures/decay.pdf
    id: fig:dup
    caption: 図
    ```

    ```bunchou-table
    id: fig:dup
    caption: 表
    | 量 | 値 |
    | a | 1 |
    ```
    """)
    #expect(throws: ParseError.self) {
        _ = try WritingLoopSupport.layout(src)
    }
}

@Test func undefinedCitationFailsLayout() throws {
    let src = WritingLoopSupport.manuscript("""
    引用 [2] は範囲外。

    == 参考文献

    1. Example, A. One entry. 2026.
    """)
    #expect(throws: ParseError.self) {
        _ = try WritingLoopSupport.layout(src)
    }
}

@Test func citationZeroFailsLayout() throws {
    let src = WritingLoopSupport.manuscript("""
    引用 [0] は不可。

    == 参考文献

    1. Example, A. One entry. 2026.
    """)
    #expect(throws: ParseError.self) {
        _ = try WritingLoopSupport.layout(src)
    }
}

@Test func captionFootnoteAndEndnoteXrefsResolve() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = WritingLoopSupport.manuscript("""
    本文。脚注[^fn]と後注[^ +en]。

    ```math label=eq:one

    a=b

    ```

    ```bunchou-figure
    path: examples/figures/decay.pdf
    id: fig:one
    caption: 図は [@eq:one] を指す
    ```

    [^fn]: 脚注は [@fig:one] を指す。
    [^ +en]: 後注は [@eq:one] を指す。
    """)
    let layout = try WritingLoopSupport.layout(src)
    let text = WritingLoopSupport.glyphText(layout)
    #expect(text.contains("式 (1)"))
    #expect(text.contains("図 1"))
}

@Test func listingAndAlgorithmIdsResolve() throws {
    let src = WritingLoopSupport.manuscript("""
    [@lst:solve] と [@alg:break] を参照する。

    ```bunchou-listing
    id: lst:solve
    caption: 行分割の入口
    func solve() {}
    ```

    ```bunchou-algorithm
    id: alg:break
    caption: 段落を行に分割する
    input: boxes
    output: breaks
    keep
    ```
    """)
    let layout = try WritingLoopSupport.layout(src)
    let text = WritingLoopSupport.glyphText(layout)
    #expect(text.contains("リスト1"))
    #expect(text.contains("Alg. 1"))
}

@Test func unlabeledListingStillTypesets() throws {
    let src = WritingLoopSupport.manuscript("""
    ```bunchou-listing
    caption: 番号なし
    func solve() {}
    ```
    """)
    let layout = try WritingLoopSupport.layout(src)
    #expect(!layout.pages.isEmpty)
}

@Test func locatorFindsFontsAndDecayFigure() throws {
    let font = FontLocator.serifJP()
    #expect(font != nil)
    #expect(ResourceLocator.resolve("fonts/NotoSerifJP-Regular.otf") != nil)
    #expect(ResourceLocator.resolve("examples/figures/decay.pdf") != nil)
    #expect(ResourceLocator.resolve("tools/math_table.py") != nil)
    #expect(ResourceLocator.resolve("tools/subset_map.py") != nil)
}

@Test func failClosedCLIWritesNoPDF() throws {
    let cases: [(String, String)] = [
        ("unknown-fence", WritingLoopSupport.manuscript("```python\nprint(1)\n```\n")),
        ("heading-3", WritingLoopSupport.manuscript("=== 深すぎる\n")),
        ("missing-figure", WritingLoopSupport.manuscript("""
        ```bunchou-figure
        path: examples/figures/does-not-exist.pdf
        caption: 欠けた図
        ```
        """)),
        ("undefined-xref", WritingLoopSupport.manuscript("参照 [@missing:id]。\n")),
        ("duplicate-id", WritingLoopSupport.manuscript("""
        ```bunchou-figure
        path: examples/figures/decay.pdf
        id: dup
        caption: 図
        ```

        ```bunchou-table
        id: dup
        caption: 表
        | 量 | 値 |
        | a | 1 |
        ```
        """)),
        ("undefined-citation", WritingLoopSupport.manuscript("""
        引用 [3]。

        == 参考文献

        1. Example, A. One entry. 2026.
        """)),
    ]
    for (name, source) in cases {
        let manuscript = try WritingLoopSupport.writeTemp(source, name: name)
        let pdf = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-\(name)-\(UUID().uuidString).pdf")
        defer {
            try? FileManager.default.removeItem(at: manuscript)
            try? FileManager.default.removeItem(at: pdf)
        }
        let result = try WritingLoopSupport.runCLI(manuscript: manuscript, output: pdf)
        #expect(result.status != 0, "\(name) exited 0: \(result.stderr)")
        #expect(!FileManager.default.fileExists(atPath: pdf.path), "\(name) wrote a PDF")
        #expect(!result.stderr.isEmpty)
    }
}

@Test func overfullWarningDoesNotFailCLI() throws {
    let long = String(repeating: "W", count: 240)
    let src = WritingLoopSupport.manuscript("""
    ```bunchou-listing
    highlight: false
    \(long)
    ```
    """)
    let manuscript = try WritingLoopSupport.writeTemp(src, name: "overfull")
    let pdf = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-overfull-\(UUID().uuidString).pdf")
    defer {
        try? FileManager.default.removeItem(at: manuscript)
        try? FileManager.default.removeItem(at: pdf)
    }
    let result = try WritingLoopSupport.runCLI(manuscript: manuscript, output: pdf)
    #expect(result.status == 0, "overfull CLI failed: \(result.stderr)")
    #expect(FileManager.default.fileExists(atPath: pdf.path))
    #expect(result.stderr.contains("overfull"))
}

@Test func cliCoverageXrefsAppearInPDF() throws {
    let manuscript = WritingLoopSupport.root.appendingPathComponent("examples/coverage-journal-tight.bch")
    let pdf = URL(fileURLWithPath: "/tmp/arena-grok-writing-loop.pdf")
    let dump = URL(fileURLWithPath: "/tmp/arena-grok-writing-loop.json")
    defer {
        try? FileManager.default.removeItem(at: pdf)
        try? FileManager.default.removeItem(at: dump)
    }
    let result = try WritingLoopSupport.runCLI(manuscript: manuscript, output: pdf, dumpLayout: dump)
    #expect(result.status == 0, "coverage CLI failed: \(result.stderr)")
    let text = try WritingLoopSupport.dumpGlyphText(dump)
    #expect(text.contains("式 (1)"))
    #expect(text.contains("図 1"))
    #expect(text.contains("表 1"))
    #expect(text.contains("定理2") || text.contains("定理 2"))
}
