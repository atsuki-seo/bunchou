import Testing
@testable import BunchouCore
import Foundation

@Test func parseFigureWidthKeysAndPlacement() throws {
    let src = StyleTestSupport.manuscript(body: """
    ```bunchou-figure
    path: examples/figures/decay.pdf
    width: 40mm
    height: 20mm
    aspect: 0.5
    placement: tbp
    caption: 寸法
    ```
    """)
    let ms = try Parser.parse(src)
    guard case .figure(let fig)? = ms.blocks.first else {
        Issue.record("expected figure")
        return
    }
    #expect(fig.width == .points(40 * 72.0 / 25.4))
    #expect(fig.heightPt == 20 * 72.0 / 25.4)
    #expect(fig.aspect == 0.5)
    #expect(fig.placement == PlacementSpecifier.parse("tbp"))
}

@Test func pdfFigureKeepsNaturalWidthWhenUnspecified() throws {
    let fig = FigureBlock(
        path: "examples/figures/decay.pdf",
        diagramSource: nil,
        pictureSource: nil,
        caption: Caption(japanese: [], english: []),
        label: nil,
        span: false
    )
    let box = try FigureMeasure.rasterBox(figure: fig, columnWidth: 240, textWidth: 480)
    #expect(box.width < 239, "unspecified PDF width stretched to the column")
    #expect(box.width > 200)
    #expect(abs(box.height / box.width - 123.329 / 231.871) < 0.05)
}

@Test func specifiedColumnWidthFillsTheColumn() throws {
    var fig = FigureBlock(
        path: "examples/figures/decay.pdf",
        diagramSource: nil,
        pictureSource: nil,
        caption: Caption(japanese: [], english: []),
        label: nil,
        span: false
    )
    fig.width = .columnWidth
    let box = try FigureMeasure.rasterBox(figure: fig, columnWidth: 240, textWidth: 480)
    #expect(abs(box.width - 240) < 0.01)
}

@Test func ipsjFigureAreasDropHere() throws {
    StyleTestSupport.useReferenceStylesheets()
    StyleRegistry.resetCaches()
    guard let bundle = try StyleRegistry.bundle(named: "article-2col-tight") else {
        Issue.record("missing article-2col-tight")
        return
    }
    #expect(bundle.floats.figureAllowsHere == false)
    #expect(bundle.floats.figureCaption == .below)
    #expect(bundle.floats.tableCaption == .above)
    let areas = bundle.floats.allowedAreas(kind: .figure, span: false, manuscript: PlacementSpecifier.parse("htbp"))
    #expect(areas.here == false)
    #expect(areas.top)
    let span = bundle.floats.allowedAreas(kind: .figure, span: true, manuscript: nil)
    #expect(span.top)
    #expect(span.here == false)
    #expect(span.bottom == false)
}

@Test func journalTightPlacesFigureCaptionBelowAndTableCaptionAbove() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/coverage-journal-tight.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw ParseError.message("fonts missing")
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    var figureChecked = false
    var tableChecked = false
    var spanAtTop = false
    for page in layout.pages {
        if let image = page.images.first {
            if let caption = page.glyphs.first(where: { $0.text == "図" && !$0.invisible && abs($0.x - image.x) < 80 }) {
                #expect(caption.y < image.y, "figure caption is not below the figure")
                figureChecked = true
            }
            let joined = page.glyphs.map(\.text).joined()
            if joined.contains("段抜") {
                let pageTop = image.y + image.height
                let bodyAbove = page.glyphs.contains { !$0.invisible && !$0.ruby && $0.size >= 9 && $0.y > pageTop + 2 }
                #expect(!bodyAbove, "spanning figure is not at page top")
                spanAtTop = true
            }
            #expect(image.width <= 500, "figure box wider than text width")
        }
        if let caption = page.glyphs.first(where: { $0.text == "表" && !$0.invisible }),
           let header = page.glyphs.first(where: { ($0.text == "量" || $0.text == "回") && !$0.invisible && abs($0.x - caption.x) < 80 }) {
            #expect(caption.y > header.y, "table caption is not above the table")
            tableChecked = true
        }
    }
    #expect(figureChecked)
    #expect(tableChecked)
    #expect(spanAtTop)
}

@Test func tikzCoveragePaintsPictureRulesAndKeepsCaptionBelow() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/coverage-tikz.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw ParseError.message("fonts missing")
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let page = layout.pages[0]
    #expect(!page.rules.isEmpty, "picture and diagram rules missing")
    let captions = page.glyphs.filter { glyph in
        glyph.text == "図" && !glyph.invisible && page.glyphs.contains { num in
            (num.text == "1" || num.text == "2" || num.text == "3") && abs(num.y - glyph.y) < 1 && num.x > glyph.x && num.x < glyph.x + 20
        }
    }.sorted { $0.y > $1.y }
    #expect(captions.count >= 3)
    func captionY(_ n: String) -> Double? {
        page.glyphs.first { glyph in
            glyph.text == "図" && !glyph.invisible && page.glyphs.contains { num in
                num.text == n && abs(num.y - glyph.y) < 1 && num.x > glyph.x && num.x < glyph.x + 20
            }
        }?.y
    }
    if let y1 = captionY("1"), let y2 = captionY("2"), let y3 = captionY("3") {
        #expect(y1 > y2 && y2 > y3, "figure captions are out of call-out order")
    } else {
        Issue.record("missing numbered figure captions")
    }
    let body = page.glyphs.first { $0.text == "O" && !$0.invisible && $0.x < 200 }
    if let body, let last = captions.last {
        #expect(last.y < body.y, "figure caption is not below the body call-out")
    }
}
