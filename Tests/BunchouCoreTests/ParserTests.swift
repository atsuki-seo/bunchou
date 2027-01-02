import Foundation
import Testing
@testable import BunchouCore

@Test func parseTextAlignBeforeParagraph() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(
        profile: "article-2col",
        extraFrontMatter: ["text-align: center"],
        body: "中央"
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard case .paragraph(_, let align)? = ms.blocks.first else {
        Issue.record("expected paragraph")
        return
    }
    #expect(align == .center)
}

@Test func parseAlignFence() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(body: """
    ```bunchou-align
    text-align: right
    右寄せ
    ```
    """)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard case .paragraph(_, let align)? = ms.blocks.first else {
        Issue.record("expected paragraph")
        return
    }
    #expect(align == .right)
}

@Test func headingFontSizeJournalOnly() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(
        extraFrontMatter: ["heading-font-size: 14pt"],
        abstract: nil,
        body: "= 見出し\n"
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.headingFontSizePt == 14)
}

@Test func rejectHeadingFontSizeOnConference() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse(StyleTestSupport.manuscript(
        profile: "article-2col",
        extraFrontMatter: ["heading-font-size: 14pt"],
        abstract: nil,
        body: "本文"
    ))
    #expect(throws: ParseError.self) {
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    }
}

@Test func trimFinalUsesB5Paper() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse(StyleTestSupport.manuscript(
        extraFrontMatter: ["trim: final"],
        body: "本文"
    ))
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.paper.lowercased() == "b5")
}

@Test func parseTableFence() throws {
    let src = StyleTestSupport.manuscript(body: """
    ```bunchou-table
    columns: l, c, r
    rules: all
    span: true
    | >2 結合 | 右 |
    | a | b |
    ```
    """)
    let ms = try Parser.parse(src)
    guard case .table(let t)? = ms.blocks.first else {
        Issue.record("expected table block")
        return
    }
    #expect(t.span)
    #expect(t.rules == .all)
    #expect(t.columnSpecs?.count == 3)
    #expect(t.rows[0][0].colspan == 2)
}

@Test func parseCaseC() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/case-c.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.columns == 2)
    #expect(ms.title.title?.contains("大会") == true)
    #expect(ms.footnotes.count == 1)
    #expect(ms.blocks.contains { if case .heading = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .table = $0 { return true }; return false })
}

@Test func rubyKinds() throws {
    let inlines = try Parser.parseInlines("日本語《にほんご》と日《に》本《ほん》語《ご》と表現力《ひょう|げん|りょく》")
    let kinds = inlines.compactMap { inline -> RubyKind? in
        if case .ruby(_, _, let k) = inline { return k }
        return nil
    }
    #expect(kinds.contains(.group))
    #expect(kinds.contains(.mono))
    #expect(kinds.contains(.jukugo))
}

@Test func parseExtras() throws {
    let wrapped = try String(contentsOfFile: "examples/with-extras.bch", encoding: .utf8)
    let ms = try Parser.parse(wrapped)
    #expect(ms.title.hasAbstractBlock)
    #expect(ms.blocks.contains { if case .figure = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .displayMath = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .references = $0 { return true }; return false })
}

@Test func parsePaperSample() throws {
    let src = try String(contentsOfFile: "examples/paper-sample.bch", encoding: .utf8)
    let ms = try Parser.parse(src)
    #expect(ms.blocks.contains { if case .listing = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .algorithm = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .theorem = $0 { return true }; return false })
}

@Test func figurePixels() {
    let px = ImageMetrics.pixels(of: "examples/figure.png")
    #expect(px?.width == 240)
    #expect(px?.height == 120)
}

@Test func mathParseFraction() throws {
    let noads = try MathParse.parse(#"\frac{1}{t}"#)
    #expect(!noads.isEmpty)
}

@Test func mathParseUprightUnit() throws {
    let noads = try MathParse.parse(#"1.0\,\mathrm{kg}"#)
    #expect(noads.count >= 3)
}

@Test func mathParseDiagram() throws {
    let noads = try MathParse.parse(#"\begin{diagram} A \arrow[r, "f"] & B \\ C & D \end{diagram}"#)
    #expect(!noads.isEmpty)
}

@Test func parseFontSizeAndLineHeight() throws {
    let src = StyleTestSupport.manuscript(
        title: "例",
        extraFrontMatter: ["font-size: 10.5pt", "line-height: 18pt"],
        abstract: nil,
        body: "本文"
    )
    let ms = try Parser.parse(src)
    #expect(ms.setup.style == "article-2col-tight")
    #expect(ms.setup.fontSize == 10.5)
    #expect(ms.setup.lineHeight == 18)
}

@Test func resolveAppliesUADefaultWhenStyleOmitted() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(profile: nil, title: "例", body: "本文")
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style.isEmpty)
    #expect(ms.setup.paper == "A4")
    #expect(ms.setup.columns == 1)
    let ua = try #require(try StyleRegistry.bundle(named: StyleRegistry.userAgentDefaultStyleName))
    #expect(ua.body.fontSize == 10.5)
}

@Test func resolveRejectsUnknownStyle() {
    let src = StyleTestSupport.manuscript(profile: "not-a-real-class", title: "例", abstract: nil, body: "本文")
    #expect(throws: ParseError.self) {
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    }
}

@Test func resolveLoadsArticleSampleStylesheet() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse(StyleTestSupport.manuscript(profile: "article", title: "例", abstract: nil, body: "本文"))
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "article")
    let bundle = try #require(try StyleRegistry.bundle(named: ms.setup.style))
    #expect(bundle.body.fontSize == 10.5)
    #expect(bundle.theoremRules.perSection == true)
}

@Test func userAgentDefaultMatchesArticleStylesheet() throws {
    StyleTestSupport.useReferenceStylesheets()
    let ua = try #require(try StyleRegistry.resolvedBundle(for: ""))
    let sample = try #require(try StyleRegistry.bundle(named: "article"))
    #expect(ua.canonicalName == sample.canonicalName)
    #expect(ua.body.fontSize == sample.body.fontSize)
    #expect(ua.marginTopMM == sample.marginTopMM)
}

@Test func documentClassDataMatchesArticle2colTightBodyTokens() throws {
    StyleTestSupport.useReferenceStylesheets()
    let bundle = try #require(try StyleRegistry.bundle(named: "article-2col-tight"))
    #expect(abs(bundle.body.fontSize - 9.574355267745954) < 1e-9)
    #expect(abs(bundle.body.lineHeight - 14.881889763779528) < 1e-6)
    #expect(abs((bundle.headingLevel1SizePt ?? 0) - 11.828037119) < 1e-9)
    #expect(!bundle.headingRules.levels.isEmpty)
    #expect(bundle.referenceListRules.entryPrefix.contains("["))
    #expect(bundle.displayMathRules.placement == .indentOneEm)
    #expect(bundle.pageBands.slots[.topCenter] != nil)
    #expect(bundle.pageBands.slots[.bottomLeft] != nil)
}

@Test func layoutEmitsPageBandSlots() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = StyleTestSupport.manuscript(
        extraFrontMatter: [
            "trim: final",
            "band-top-center: 情報処理学会論文誌 Vol.65 No.12",
            "band-bottom-left: 受付 2024年3月15日　採録 2024年8月1日",
            "authors:",
            "  - name: 著",
        ],
        body: "= 本文\n"
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.bandLiterals[PageBandLiteralKey(slot: .topCenter, master: nil)]?.contains("65") == true)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let text = layout.pages.flatMap(\.glyphs).map(\.text).joined()
    #expect(text.contains("Vol.65"))
}

@Test func documentClassRejectsLegacyRunningHeadKeys() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let bad = """
    {
      "canonicalName": "legacy-running-head",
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
      "referenceBracket": false,
      "pageStyle": { "runningHead": "章", "slots": {} }
    }
    """
    try bad.write(to: dir.appendingPathComponent("legacy-running.json"), atomically: true, encoding: .utf8)
    do {
        _ = try StyleCatalog.load(extraDirectories: [dir, StyleTestSupport.referenceStylesDirectory])
        Issue.record("legacy runningHead class loaded")
    } catch {
        let text = String(describing: error)
        #expect(text.contains("legacy-running.json"))
        #expect(text.contains("runningHead"))
        #expect(!text.contains("unknown style"))
    }
}

@Test func documentClassRejectsForbiddenPageStyleKeys() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let bad = """
    {
      "canonicalName": "forbidden-page-style",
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
      "referenceBracket": false,
      "pageStyle": { "metadataLines": [], "header": { "fontSizePt": 9, "offsetMM": 0 } }
    }
    """
    try bad.write(to: dir.appendingPathComponent("forbidden.json"), atomically: true, encoding: .utf8)
    do {
        _ = try StyleCatalog.load(extraDirectories: [dir, StyleTestSupport.referenceStylesDirectory])
        Issue.record("forbidden pageStyle class loaded")
    } catch {
        let text = String(describing: error)
        #expect(text.contains("forbidden.json"))
        #expect(text.contains("metadataLines") || text.contains("header"))
        #expect(!text.contains("unknown style"))
    }
}

@Test func parseManuscriptTypeAndEnglishAffiliation() throws {
    let ms = try Parser.parse(StyleTestSupport.manuscript(
        extraFrontMatter: ["manuscript-type: 研究論文", "affiliation-en: Example University"],
        abstract: nil,
        body: "本文"
    ))
    #expect(ms.title.manuscriptType == "研究論文")
    #expect(ms.title.englishAffiliations == ["Example University"])
}

@Test func resolvePrefersManuscriptOverCLIAndConfig() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse(StyleTestSupport.manuscript(profile: "article-2col", title: "例", abstract: nil, body: "本文"))
    try StyleResolution.resolve(&ms, cliStyle: "letter", configDefaultStyle: "article-2col-tight")
    #expect(ms.setup.style == "article-2col")
}

@Test func parseRejectsInvalidFontSizeAndLineHeight() {
    let bad = [
        "font-size: 10.5",
        "font-size: 10.5mm",
        "font-size: huge",
        "font-size: 0pt",
        "font-size: -3pt",
        "line-height: 18",
        "line-height: 18mm",
        "line-height: wide",
        "line-height: 0pt",
        "line-height: -2pt",
    ]
    for key in bad {
        let src = StyleTestSupport.manuscript(title: "例", extraFrontMatter: [key], abstract: nil, body: "本文")
        #expect(throws: ParseError.self) {
            try Parser.parse(src)
        }
    }
}

@Test func layoutRejectsInkTallerThanLeading() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    func resolved(_ extra: [String], body: String = "あいうえお") throws -> Manuscript {
        var ms = try Parser.parse(StyleTestSupport.manuscript(title: "例", extraFrontMatter: extra, abstract: nil, body: body))
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        return ms
    }
    let collide = try resolved(["font-size: 13.8pt"])
    #expect(throws: ParseError.self) {
        _ = try Typesetter.layout(collide, fonts: fonts)
    }
    let tight = try resolved(["font-size: 13.5pt"])
    _ = try Typesetter.layout(tight, fonts: fonts)
    let shortLead = try resolved(["line-height: 10pt"])
    #expect(throws: ParseError.self) {
        _ = try Typesetter.layout(shortLead, fonts: fonts)
    }
    let okLead = try resolved(["line-height: 10.4pt"])
    _ = try Typesetter.layout(okLead, fonts: fonts)
}

@Test func parseAcknowledgmentAndAppendix() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(body: """
    = 方法
    本文
    == 謝辞
    協力に感謝する。
    == 付録
    = 補足
    付録本文
    """)
    let ms = try Parser.parse(src)
    #expect(ms.blocks.contains { if case .acknowledgment = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .appendix = $0 { return true }; return false })
}

@Test func parseCRLFFrontMatter() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(title: "例", body: "本文")
        .replacingOccurrences(of: "\n", with: "\r\n")
    let ms = try Parser.parse(src)
    #expect(ms.title.title == "例")
}