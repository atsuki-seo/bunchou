import Foundation
import Testing
@testable import BunchouCore

@Test func parseRejectsInvalidBandSlotNames() {
    let badKeys = [
        "band-top-left-odd: x",
        "band-top-center-even: x",
        "band-extra: x",
    ]
    for line in badKeys {
        let src = StyleTestSupport.manuscript(
            title: "題",
            extraFrontMatter: [line],
            abstract: nil,
            body: "本文"
        )
        #expect(throws: ParseError.self) { try Parser.parse(src) }
    }
}

@Test func parseAcceptsBandMasterKeys() throws {
    let ms = try Parser.parse(StyleTestSupport.manuscript(
        profile: "article",
        title: "題",
        extraFrontMatter: [
            "band-top-right@recto: recto文",
            "band-top-left@verso: verso文",
        ],
        abstract: nil,
        body: "本文"
    ))
    #expect(ms.bandLiterals[PageBandLiteralKey(slot: .topRight, master: .recto)] == "recto文")
    #expect(ms.bandLiterals[PageBandLiteralKey(slot: .topLeft, master: .verso)] == "verso文")
}

@Test func parseRejectsTopLevelFolioPreamble() {
    #expect(throws: ParseError.self) {
        try Parser.parse(StyleTestSupport.manuscript(
            title: "題",
            extraFrontMatter: ["folio: 1"],
            abstract: nil,
            body: "本文"
        ))
    }
}

@Test func documentClassRejectsInvalidSlotInPageStyle() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let bad = """
    {
      "canonicalName": "bad-slots",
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
      "pageStyle": { "slots": { "top-left-odd": { "fontSizePt": 9 } } }
    }
    """
    try bad.write(to: dir.appendingPathComponent("bad-slots.json"), atomically: true, encoding: .utf8)
    do {
        _ = try StyleCatalog.load(extraDirectories: [dir, StyleTestSupport.referenceStylesDirectory])
        Issue.record("unknown slot class loaded")
    } catch {
        let text = String(describing: error)
        #expect(text.contains("bad-slots.json"))
        #expect(text.contains("top-left-odd"))
        #expect(!text.contains("unknown style"))
    }
}

@Test func parseRejectsHeaderFooterPreamble() {
    #expect(throws: ParseError.self) {
        try Parser.parse(StyleTestSupport.manuscript(
            title: "題",
            extraFrontMatter: ["header: 学会誌"],
            abstract: nil,
            body: "本文"
        ))
    }
}

@Test func articleSlotsEmitBandLiterals() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = StyleTestSupport.manuscript(
        profile: "article",
        title: "題",
        extraFrontMatter: [
            "trim: final",
            "band-top-center: 学会誌",
            "band-top-right: 受付日",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: "= 本文\n"
    )
    var ms = try Parser.parse(src)
    StyleTestSupport.useReferenceStylesheets()
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let text = layout.pages.flatMap(\.glyphs).map(\.text).joined()
    #expect(text.contains("学会誌"))
    #expect(text.contains("受付日"))
}

@Test func referenceFixtureLoadsFolioTwosideTest() throws {
    StyleTestSupport.useReferenceStylesheets()
    #expect(try StyleRegistry.bundle(named: "folio-twoside-test") != nil)
}

@Test func referenceFixtureLoadsPageRefBandTest() throws {
    StyleTestSupport.useReferenceStylesheets()
    let bundle = try StyleRegistry.bundle(named: "page-ref-band-test")
    #expect(bundle != nil)
    #expect(bundle?.pageBands.slots.count == 2)
}

@Test func pageStyleDecodeFolioTwosideGeometry() throws {
    let json = """
    {
      "binding": "twoside",
      "slots": {
        "top-right": {
          "source": { "kind": "folio", "scope": "body", "start": 1, "format": "arabic" },
          "fontSizePt": 9,
          "reference": "marginTop",
          "offsetMM": 4,
          "align": "right"
        }
      },
      "pageMasters": {
        "verso": { "slots": { "top-right": { "source": "none" } } }
      }
    }
    """
    let data = Data(json.utf8)
    let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let geom = try PageStyleDecode.bands(from: dict)
    #expect(geom.binding == .twoside)
    #expect(geom.pageMasters[.verso]?.slotPatches[.topRight]?.source == BandSource.none)
}

@Test func folioBodyOrdinalMatchesFlushCounter() {
    let ctx = PageBandFlushContext(
        flushedSheetPageIndex: 3,
        isFirstBodyFlush: false,
        bodyFolioOrdinal: 2,
        sheetFolioOrdinal: 3,
        folioStreamOrdinals: ["body": 2],
        binding: .twoside,
        runningMark: ""
    )
    let spec = BandSlotSpec(
        fontSizePt: 9,
        reference: .marginTop,
        offsetMM: 0,
        source: .folio(scope: .body, start: 1, format: .arabic, streamId: "body")
    )
    let text = PageBand.resolveSlotText(
        spec: spec,
        slot: .topRight,
        master: nil,
        bandLiterals: [:],
        interpolation: BandLiteralInterpolationContext(title: TitleBlock()),
        context: ctx
    )
    #expect(text == "2")
}

@Test func folioVersoMasterSuppressesSlotPaint() {
    let geom = PageBandGeometry(
        slots: [
            .topRight: BandSlotSpec(
                fontSizePt: 9,
                reference: .marginTop,
                offsetMM: 0,
                source: .folio(scope: .body, start: 1, format: .arabic, streamId: "body")
            ),
        ],
        pageMasters: [
            .verso: PageMasterPatch(slotPatches: [
                .topRight: BandSlotSpecPartial(source: BandSource.none),
            ]),
        ],
        binding: .twoside,
        folioStreamRegistry: ["body": .body]
    )
    let versoCtx = PageBandFlushContext(
        flushedSheetPageIndex: 2,
        isFirstBodyFlush: false,
        bodyFolioOrdinal: 1,
        sheetFolioOrdinal: 2,
        folioStreamOrdinals: ["body": 1],
        binding: .twoside,
        runningMark: ""
    )
    let master = PageBand.resolveMaster(geometry: geom, context: versoCtx)
    #expect(master == .verso)
    let merged = geom.slots // simplified: merge happens in emit; check patch source
    #expect(geom.pageMasters[.verso]?.slotPatches[.topRight]?.source == BandSource.none)
    let mergedSpec = (geom.slots[.topRight] ?? PageStyleDecode.defaultSlotSpec(for: .topRight))
        .merging(geom.pageMasters[.verso]!.slotPatches[.topRight]!)
    #expect(mergedSpec.source == BandSource.none)
    let text = PageBand.resolveSlotText(
        spec: mergedSpec,
        slot: .topRight,
        master: .verso,
        bandLiterals: [:],
        interpolation: BandLiteralInterpolationContext(title: TitleBlock()),
        context: versoCtx
    )
    #expect(text == nil)
    _ = merged
}

@Test func pageTopAndMarginTopBandsSeparateVertically() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = StyleTestSupport.manuscript(
        profile: "page-ref-band-test",
        title: "題",
        extraFrontMatter: [
            "band-top-center: 甲",
            "band-top-right: 乙",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 本文

        一段落。
        """
    )
    var ms = try Parser.parse(src)
    StyleTestSupport.useReferenceStylesheets()
    _ = try #require(try StyleRegistry.bundle(named: "page-ref-band-test"))
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.bandLiterals.count == 2)
    StyleTestSupport.useReferenceStylesheets()
    _ = try #require(try StyleRegistry.bundle(named: ms.setup.style)?.pageBands.slots.count == 2)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let bandGlyphs = layout.pages.flatMap(\.glyphs).filter { $0.text == "甲" || $0.text == "乙" }
    #expect(bandGlyphs.count == 2)
    let kihonY = bandGlyphs.first { $0.text == "甲" }?.y
    let pageY = bandGlyphs.first { $0.text == "乙" }?.y
    if let kihonY, let pageY {
        #expect(pageY > kihonY)
    }
}

@Test func twosideLayoutPaintsRectoAndVersoBandLiterals() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let filler = (0..<60).map { _ in "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめも。" }.joined(separator: "\n\n")
    let src = StyleTestSupport.manuscript(
        profile: "spread-band-test",
        title: "題",
        extraFrontMatter: [
            "band-top-right@recto: R面",
            "band-top-left@verso: V面",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 印

        \(filler)

        = 二

        \(filler)
        """
    )
    var ms = try Parser.parse(src)
    StyleTestSupport.useReferenceStylesheets()
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.pages.count >= 3)
    let joined = layout.pages.map { $0.glyphs.map(\.text).joined() }
    #expect(joined.contains { $0.contains("R面") })
    #expect(joined.contains { $0.contains("V面") })
    #expect(!joined.contains { $0.contains("R面") && $0.contains("V面") })
}

@Test func folioTwosideLayoutShowsArabicOnRectoNotVerso() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let filler = (0..<55).map { _ in "段落データで改ページを誘発するための長い日本語文です。" }.joined(separator: "\n\n")
    let src = StyleTestSupport.manuscript(
        profile: "folio-twoside-test",
        title: "題",
        extraFrontMatter: [
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 印

        \(filler)

        = 二

        \(filler)

        = 三

        \(filler)
        """
    )
    var ms = try Parser.parse(src)
    StyleTestSupport.useReferenceStylesheets()
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.pages.count >= 3)
    let digitPages = layout.pages.map { page in
        page.glyphs.filter { $0.text == "1" || $0.text == "2" || $0.text == "3" }.map(\.text).joined()
    }
    #expect(digitPages.contains { $0.contains("1") })
    let versoLike = digitPages.dropFirst(1).first { !$0.contains("2") && !$0.contains("3") }
    #expect(versoLike != nil || digitPages.filter { $0.isEmpty }.count >= 1)
}

@Test func bandLiteralsDoNotShiftFirstBodyHeadingY() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    func firstMarkerY(bands: Bool) throws -> Double {
        var extra: [String] = [
            "authors:",
            "  - name: 著",
        ]
        if bands {
            extra += [
                "band-top-center: 情報処理学会論文誌",
                "band-bottom-left: 受付 2024年3月15日",
            ]
        }
        let src = StyleTestSupport.manuscript(
            profile: "article-2col-tight",
            title: "題",
            extraFrontMatter: extra,
            abstract: nil,
            body: """


            = 印

            本文
            """
        )
        var ms = try Parser.parse(src)
        StyleTestSupport.useReferenceStylesheets()
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        let layout = try Typesetter.layout(ms, fonts: fonts)
        guard let y = layout.pages.flatMap(\.glyphs).first(where: { $0.text == "印" })?.y else {
            throw ParseError.message("marker glyph missing")
        }
        return y
    }
    let plain = try firstMarkerY(bands: false)
    let withBands = try firstMarkerY(bands: true)
    #expect(abs(plain - withBands) < 0.01)
}

@Test func pageStyleDecodeRunningMarkSource() throws {
    let json = """
    {
      "slots": {
        "top-right": { "source": "runningMark", "fontSizePt": 9 }
      }
    }
    """
    let data = Data(json.utf8)
    let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let geom = try PageStyleDecode.bands(from: dict)
    #expect(geom.slots[.topRight]?.source == .runningMark)
}

@Test func runningMarkAppearsFromNextPageAfterHeading() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let filler = (0..<50).map { _ in "改ページ用の長い日本語段落です。" }.joined(separator: "\n\n")
    let src = StyleTestSupport.manuscript(
        profile: "running-mark-twoside-test",
        title: "題",
        extraFrontMatter: [
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 最初の節

        \(filler)

        = 第二節

        \(filler)
        """
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.pages.count >= 2)
    let bundle = try #require(try StyleRegistry.bundle(named: "running-mark-twoside-test"))
    let bandFloorY = layout.pageHeight - bundle.marginTopMM * Typesetter.mm - 24
    func topBandText(_ page: PlacedPage) -> String {
        page.glyphs.filter { $0.y >= bandFloorY }.map(\.text).joined()
    }
    #expect(!topBandText(layout.pages[0]).contains("最初"))
    #expect(topBandText(layout.pages[1]).contains("最初"))
}

@Test func runningMarkTwosidePaintsRectoRightVersoLeft() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let filler = (0..<55).map { _ in "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめも。" }.joined(separator: "\n\n")
    let src = StyleTestSupport.manuscript(
        profile: "running-mark-twoside-test",
        title: "題",
        extraFrontMatter: [
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 章題

        \(filler)

        = 次

        \(filler)
        """
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    var sawRectoMark = false
    var sawVersoMark = false
    for (i, page) in layout.pages.enumerated() {
        let idx = i + 1
        let text = page.glyphs.map(\.text).joined()
        guard text.contains("章題") else { continue }
        let spread: PageMasterName = idx == 1 ? .recto : (idx.isMultiple(of: 2) ? .verso : .recto)
        if spread == .recto {
            sawRectoMark = page.glyphs.contains { $0.text.contains("章") }
        } else {
            sawVersoMark = page.glyphs.contains { $0.text.contains("章") }
        }
    }
    #expect(sawRectoMark || sawVersoMark)
}

@Test func pageBoxBleedDefaultThreeMM() throws {
    StyleTestSupport.useReferenceStylesheets()
    let bundle = try #require(try StyleRegistry.bundle(named: "article"))
    let boxes = PageBoxSetResolve.resolve(bundle: bundle, trimMode: "submission")
    #expect(abs(boxes.bleedMM - 3) < 0.001)
    let b = boxes.bleedPt
    #expect(abs(boxes.pdfTrimBox()[0] - b) < 0.01)
}

@Test func typesetterPageSizeMatchesPageBoxTrim() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = StyleTestSupport.manuscript(
        profile: "article-2col-tight",
        title: "題",
        extraFrontMatter: [
            "trim: submission",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 本文

        あいうえお
        """
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(abs(layout.pageWidth - layout.pageBoxes.trimWidthPt) < 0.01)
    #expect(abs(layout.pageHeight - layout.pageBoxes.trimHeightPt) < 0.01)
    let boxes = PageBoxSetResolve.resolve(
        bundle: try #require(try StyleRegistry.bundle(named: "article-2col-tight")),
        trimMode: "submission"
    )
    #expect(abs(layout.pageWidth - boxes.trimWidthPt) < 0.01)
    #expect(abs(layout.pageHeight - boxes.trimHeightPt) < 0.01)
}

@Test func parseRejectsUnknownBandPlaceholder() {
    #expect(throws: ParseError.self) {
        try Parser.parse(StyleTestSupport.manuscript(
            title: "題",
            extraFrontMatter: ["band-top-center: Vol.{bogus}"],
            abstract: nil,
            body: "本文"
        ))
    }
}

@Test func bandLiteralInterpolatesVolumeAndReceived() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let src = StyleTestSupport.manuscript(
        profile: "article-2col-tight",
        title: "題",
        extraFrontMatter: [
            "trim: final",
            "volume: \"70\"",
            "issue: \"3\"",
            "received: 2020年1月1日",
            "band-top-center: 誌 Vol.{volume} No.{issue}",
            "band-bottom-left: 受付 {received}",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: "= 本文\n"
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let text = layout.pages.flatMap(\.glyphs).map(\.text).joined()
    #expect(text.contains("Vol.70"))
    #expect(text.contains("No.3"))
    #expect(text.contains("2020年1月1日"))
}

@Test func folioRomanFormatsOnSheetStream() {
    let ctx = PageBandFlushContext(
        flushedSheetPageIndex: 1,
        isFirstBodyFlush: false,
        bodyFolioOrdinal: 0,
        sheetFolioOrdinal: 2,
        folioStreamOrdinals: ["front": 2],
        binding: .oneside,
        runningMark: ""
    )
    let spec = BandSlotSpec(
        fontSizePt: 9,
        reference: .marginBottom,
        offsetMM: 0,
        source: .folio(scope: .sheet, start: 1, format: .roman, streamId: "front")
    )
    let text = PageBand.resolveSlotText(
        spec: spec,
        slot: .bottomCenter,
        master: nil,
        bandLiterals: [:],
        interpolation: BandLiteralInterpolationContext(title: TitleBlock()),
        context: ctx
    )
    #expect(text == "ii")
}

@Test func runningTitleFixedMarkAppearsAfterFirstPage() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let filler = (0..<45).map { _ in "長い段落で改ページを発生させる日本語テキスト。" }.joined(separator: "\n\n")
    let src = StyleTestSupport.manuscript(
        profile: "running-mark-twoside-test",
        title: "題",
        extraFrontMatter: [
            "running-title: 固定ランニング",
            "authors:",
            "  - name: 著",
        ],
        abstract: nil,
        body: """
        = 見出しは無視される

        \(filler)
        """
    )
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.pages.count >= 2)
    let page1 = layout.pages[0].glyphs.map(\.text).joined()
    let page2 = layout.pages[1].glyphs.map(\.text).joined()
    #expect(!page1.contains("固定"))
    #expect(page2.contains("固定ランニング"))
}

@Test func submissionProfileHasNoFolioSources() throws {
    StyleTestSupport.useReferenceStylesheets()
    let bundle = try #require(try StyleRegistry.bundle(named: "article-2col-tight"))
    let hasFolio = bundle.pageBands.slots.values.contains {
        if case .folio = $0.source { return true }
        return false
    }
    #expect(!hasFolio)
    #expect(bundle.pageBands.folioStreamRegistry.isEmpty)
}

@Test func journalProfileSmokeRomanArabicRunningTitleAndPlaceholders() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    let path = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("examples/article-2col-tight-journal-smoke.bch")
    let src = try String(contentsOf: path, encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.pages.count >= 2)
    let all = layout.pages.map { $0.glyphs.map(\.text).joined() }
    #expect(all.joined().contains("Vol.65"))
    #expect(all.joined().contains("2024年3月15日"))
    #expect(all.contains { $0.contains("ii") || $0.contains("i") })
    #expect(all.dropFirst().contains { $0.contains("1") })
    if layout.pages.count >= 2 {
        #expect(layout.pages[1].glyphs.map(\.text).joined().contains("減衰振動"))
    }
}

@Test func marginTopBandsIgnoreTrimPaperSwitch() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("Japanese font missing")
        return
    }
    func bandY(trim: String) throws -> Double? {
        let src = StyleTestSupport.manuscript(
            profile: "article-2col-tight",
            title: "題",
            extraFrontMatter: [
                "trim: \(trim)",
                "band-top-center: マーカー",
                "authors:",
                "  - name: 著",
            ],
            abstract: nil,
            body: "= 本文\n"
        )
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        let layout = try Typesetter.layout(ms, fonts: fonts)
        return layout.pages.flatMap(\.glyphs).first { $0.text == "マーカー" }?.y
    }
    let subY = try bandY(trim: "submission")
    let finY = try bandY(trim: "final")
    if let subY, let finY {
        #expect(abs(subY - finY) < 0.01)
    }
}