import Testing
@testable import BunchouCore

@Test func parseTextAlignBeforeParagraph() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    style: article-2col
    title: t
    text-align: center
    中央
    """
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
    let src = """
    style: article-2col-tight
    title: t
    abstract: a
    ::: align
    text-align: right
    右寄せ
    :::
    """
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
    let src = """
    style: article-2col-tight
    title: t
    heading-font-size: 14pt
    # 見出し
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.headingFontSizePt == 14)
}

@Test func rejectHeadingFontSizeOnConference() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse("""
    style: article-2col
    title: t
    heading-font-size: 14pt
    本文
    """)
    #expect(throws: ParseError.self) {
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    }
}

@Test func trimFinalUsesB5Paper() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse("""
    style: article-2col-tight
    title: t
    abstract: a
    trim: final
    本文
    """)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.paper.lowercased() == "b5")
}

@Test func parseTableFence() throws {
    let src = """
    style: article-2col-tight
    title: t
    abstract: a
    ::: table
    columns: l, c, r
    rules: all
    span: true
    | >2 結合 | 右 |
    | a | b |
    :::
    """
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
    let src = try String(contentsOfFile: "examples/case-c.txt", encoding: .utf8)
    let ms = try Parser.parse(src)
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
    let src = try String(contentsOfFile: "examples/with-extras.txt", encoding: .utf8)
    let ms = try Parser.parse(src)
    #expect(ms.title.hasAbstractBlock)
    #expect(ms.blocks.contains { if case .figure = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .displayMath = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .references = $0 { return true }; return false })
}

@Test func parsePaperSample() throws {
    let src = try String(contentsOfFile: "examples/paper-sample.txt", encoding: .utf8)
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
    let src = """
    style: article-2col-tight
    font-size: 10.5pt
    line-height: 18pt
    title: 例
    本文
    """
    let ms = try Parser.parse(src)
    #expect(ms.setup.style == "article-2col-tight")
    #expect(ms.setup.fontSize == 10.5)
    #expect(ms.setup.lineHeight == 18)
}

@Test func resolveAppliesUADefaultWhenStyleOmitted() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    title: 例
    abstract: 概要
    本文
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style.isEmpty)
    #expect(ms.setup.paper == "A4")
    #expect(ms.setup.columns == 1)
    #expect(ms.setup.marginTopMM == 25)
    #expect(ms.setup.marginBottomMM == 25)
    #expect(ms.setup.marginLeftMM == 25)
    #expect(ms.setup.marginRightMM == 25)
    #expect(ms.setup.columnGapMM == 7)
    let ua = try #require(StyleRegistry.bundle(named: StyleRegistry.userAgentDefaultStyleName))
    #expect(ua.body.fontSize == 10.5)
    #expect(ua.body.lineHeight == 16.5)
}

@Test func resolveRejectsUnknownStyle() {
    let src = """
    style: not-a-real-class
    title: 例
    本文
    """
    #expect(throws: ParseError.self) {
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    }
}

@Test func resolveLoadsArticleSampleStylesheet() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse("""
    style: article
    title: 例
    本文
    """)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "article")
    let bundle = try #require(StyleRegistry.bundle(named: ms.setup.style))
    #expect(bundle.body.fontSize == 10.5)
    #expect(bundle.theoremRules.perSection == true)
}

@Test func userAgentDefaultMatchesArticleStylesheet() throws {
    StyleTestSupport.useReferenceStylesheets()
    let ua = try #require(StyleRegistry.resolvedBundle(for: ""))
    let sample = try #require(StyleRegistry.bundle(named: "article"))
    #expect(ua.canonicalName == sample.canonicalName)
    #expect(ua.body.fontSize == sample.body.fontSize)
    #expect(ua.marginTopMM == sample.marginTopMM)
}

@Test func documentClassDataMatchesArticle2colTightBodyTokens() throws {
    StyleTestSupport.useReferenceStylesheets()
    let bundle = try #require(StyleRegistry.bundle(named: "article-2col-tight"))
    #expect(abs(bundle.body.fontSize - 9.574355267745954) < 1e-9)
    #expect(abs(bundle.body.lineHeight - 14.881889763779528) < 1e-6)
    #expect(abs((bundle.headingLevel1SizePt ?? 0) - 11.828037119) < 1e-9)
    #expect(!bundle.headingRules.levels.isEmpty)
    #expect(bundle.referenceListRules.entryPrefix.contains("["))
    #expect(bundle.displayMathRules.placement == .indentOneEm)
    guard case .whenTrim(_, let furniture) = bundle.pageFurniture else {
        Issue.record("article-2col-tight final furniture missing")
        return
    }
    #expect(furniture.metadataLines.count == 2)
}

@Test func layoutEmitsJournalArticleMetadata() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = """
    style: article-2col-tight
    trim: final
    volume: 65
    issue: 12
    received-date: 2024年3月15日
    accepted-date: 2024年8月1日
    title: 題
    author: 著
    # 本文
  """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.articleMetadata.volume == "65")
    #expect(ms.setup.trim == "final")
    let bundle = try #require(StyleRegistry.bundle(named: ms.setup.style))
    guard case .whenTrim(_, let furniture) = bundle.pageFurniture else {
        Issue.record("missing furniture")
        return
    }
    let banner = PageStyleDecode.formatMetadata(furniture.metadataLines[0].format, metadata: ms.articleMetadata)
    #expect(banner?.contains("65") == true)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let text = layout.pages.flatMap(\.glyphs).map(\.text).joined()
    #expect(text.contains("Vol.65"))
    #expect(text.contains("受付"))
}

@Test func parseManuscriptTypeAndEnglishAffiliation() throws {
    let ms = try Parser.parse("""
    style: article-2col-tight
    manuscript-type: 研究論文
    title: 題
    affiliation-en: Example University
    本文
    """)
    #expect(ms.title.manuscriptType == "研究論文")
    #expect(ms.title.englishAffiliations == ["Example University"])
}

@Test func resolvePrefersManuscriptOverCLIAndConfig() throws {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse("""
    style: article-2col
    title: 例
    本文
    """)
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
        let src = """
        style: article-2col-tight
        \(key)
        title: 例
        本文
        """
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
    func resolved(_ src: String) throws -> Manuscript {
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        return ms
    }
    let collide = try resolved("""
    style: article-2col-tight
    font-size: 13.8pt
    title: 例
    あいうえお
    """)
    #expect(throws: ParseError.self) {
        _ = try Typesetter.layout(collide, fonts: fonts)
    }
    let tight = try resolved("""
    style: article-2col-tight
    font-size: 13.5pt
    title: 例
    あいうえお
    """)
    _ = try Typesetter.layout(tight, fonts: fonts)
    let shortLead = try resolved("""
    style: article-2col-tight
    line-height: 10pt
    title: 例
    あいうえお
    """)
    #expect(throws: ParseError.self) {
        _ = try Typesetter.layout(shortLead, fonts: fonts)
    }
    let okLead = try resolved("""
    style: article-2col-tight
    line-height: 10.4pt
    title: 例
    あいうえお
    """)
    _ = try Typesetter.layout(okLead, fonts: fonts)
}

@Test func parseAcknowledgmentAndAppendix() throws {
    let src = """
    style: article-2col-tight
    title: 例
    abstract: 概要
    # 方法
    本文
    ## 謝辞
    協力に感謝する。
    ## 付録
    # 補足
    付録本文
    """
    let ms = try Parser.parse(src)
    #expect(ms.blocks.contains { if case .acknowledgment = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .appendix = $0 { return true }; return false })
}
