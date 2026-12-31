import Testing
@testable import BunchouCore
import Foundation

private func layoutManuscript(_ path: String) throws -> LayoutResult {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: path, encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    return try Typesetter.layout(ms, fonts: fonts)
}

private func lines(of glyphs: [PlacedGlyph], pageWidth: Double) -> [String] {
    let visible = glyphs.filter { !$0.invisible && !$0.ruby && !$0.text.isEmpty }
    let mid = pageWidth / 2
    let grouped = Dictionary(grouping: visible) { glyph -> String in
        let col = glyph.x < mid ? "L" : "R"
        return "\(col)-\(Int((glyph.y * 2).rounded()))"
    }
    return grouped.keys.sorted().map { key in
        grouped[key]!.sorted { $0.x < $1.x }.map(\.text).joined()
    }
}

private func glyphs(matching text: String, in glyphs: [PlacedGlyph]) -> [PlacedGlyph] {
    glyphs.filter { $0.text == text && !$0.invisible }
}

@Test func compactTableDoesNotOverlapHeading() throws {
    let layout = try layoutManuscript("examples/coverage-compact.bch")
    let glyphs = layout.pages.flatMap(\.glyphs)
    let heading = glyphs.first { $0.text == "効" }
    let caption = glyphs.first { $0.text == "表" }
    #expect(heading != nil)
    #expect(caption != nil)
    guard let heading, let caption else { return }
    let header = glyphs.first { $0.text == "量" && abs($0.x - caption.x) < 24 }
    #expect(header != nil)
    if let header {
        #expect(abs(heading.y - header.y) > 8, "table header shares a baseline with the section heading")
        #expect(caption.y > header.y + 2, "table caption is not above the table body")
    }
}

@Test func westernTableKeepsCaptionWithBody() throws {
    let layout = try layoutManuscript("examples/coverage-western.bch")
    let glyphs = layout.pages.flatMap(\.glyphs)
    let intro = glyphs.first { $0.text == "I" && $0.size > 10 }
    let quantity = glyphs.filter { $0.text == "Q" }
    #expect(!quantity.isEmpty)
    if let intro {
        for q in quantity {
            #expect(abs(q.y - intro.y) > 8, "table header overlaps Introduction")
        }
    }
    let caption = glyphs.first { $0.text == "表" }
    let mass = glyphs.first { glyph in
        glyph.text == "M" && caption.map { abs(glyph.x - $0.x) < 24 } ?? false
    }
    if let caption, let mass {
        #expect(caption.y > mass.y, "western table caption is below the table body")
    }
    if quantity.count >= 2, let first = quantity.first, let last = quantity.last, let caption {
        #expect(abs(first.y - last.y) < 2 || last.y < caption.y, "table header copies are split away from the caption")
    }
}

@Test func letterFigureSitsBelowPrecedingLine() throws {
    let layout = try layoutManuscript("examples/coverage-letter.bch")
    guard let image = layout.pages.flatMap(\.images).first else {
        Issue.record("letter manuscript placed no figure")
        return
    }
    let glyphs = layout.pages.flatMap(\.glyphs).filter { !$0.invisible && !$0.ruby }
    let above = glyphs.filter { $0.y > image.y + image.height + 0.5 }
    if let closest = above.min(by: { $0.y < $1.y }) {
        #expect(closest.y >= image.y + image.height + 4, "figure top is too close to preceding baseline \(closest.text)")
    }
}

@Test func conferenceFigureSitsBelowPrecedingLine() throws {
    let layout = try layoutManuscript("examples/coverage-conference.bch")
    guard let image = layout.pages.flatMap(\.images).first else {
        Issue.record("conference manuscript placed no figure")
        return
    }
    let glyphs = layout.pages[0].glyphs.filter { !$0.invisible && !$0.ruby }
    let above = glyphs.filter { glyph in
        glyph.x < image.x + image.width && glyph.y > image.y + image.height + 0.5
    }
    if let closest = above.min(by: { $0.y < $1.y }) {
        #expect(closest.y >= image.y + image.height + 4, "conference figure top is too close to preceding baseline \(closest.text)")
    }
}

@Test func englishAbstractKeepsProfileOnOneLine() throws {
    let layout = try layoutManuscript("examples/english-paper-sample.bch")
    let reconstructed = lines(of: layout.pages[0].glyphs, pageWidth: layout.pageWidth)
    #expect(reconstructed.contains { $0.contains("profile") }, "abstract split the word profile: \(reconstructed.filter { $0.contains("pr") || $0.contains("ofile") })")
}

@Test func spanningFigureStartsAPage() throws {
    let layout = try layoutManuscript("examples/article-2col-tight-repr.bch")
    #expect(!layout.pages.isEmpty)
    let pageWithFigure = layout.pages.first { !$0.images.isEmpty }
    #expect(pageWithFigure != nil, "spanning figure missing from layout")
    if let page = pageWithFigure, let image = page.images.first {
        let caption = page.glyphs.first { $0.text == "図" && !$0.invisible && $0.y < image.y }
        #expect(caption != nil, "figure caption is not below the spanning figure")
        let bodyAbove = page.glyphs.filter { !$0.invisible && !$0.ruby && $0.y > image.y + image.height + 2 && $0.size >= 9 }
        #expect(bodyAbove.isEmpty, "spanning figure is not at the top of its page")
    }
}

@Test func tableCaptionStaysWithTableBody() throws {
    let layout = try layoutManuscript("examples/article-2col-tight-repr.bch")
    var found = false
    for page in layout.pages {
        guard let caption = page.glyphs.first(where: { $0.text == "表" && !$0.invisible }),
              let header = page.glyphs.first(where: { $0.text == "量" && !$0.invisible })
        else { continue }
        found = true
        #expect(abs(caption.x - header.x) < 80, "table caption and header landed in different columns")
        #expect(caption.y > header.y, "table caption is not above the table body")
    }
    #expect(found, "table caption and body were not on the same page")
}

@Test func spanningFigurePrecedesLaterAppendix() throws {
    let layout = try layoutManuscript("examples/article-2col-tight-repr.bch")
    var figurePage: Int?
    for (pageIndex, page) in layout.pages.enumerated() {
        if let image = page.images.first {
            figurePage = pageIndex
            let top = image.y + image.height
            let bodyAbove = page.glyphs.contains { !$0.invisible && !$0.ruby && $0.size >= 9 && $0.y > top + 2 }
            #expect(!bodyAbove, "spanning figure is not at the page top")
            break
        }
    }
    #expect(figurePage != nil)
}

@Test func tortureSpanningFigurePrecedesClosingParagraph() throws {
    let layout = try layoutManuscript("examples/torture-page-boundary.bch")
    var figureMarks: [(page: Int, y: Double)] = []
    var closing: (page: Int, y: Double)?
    for (pageIndex, page) in layout.pages.enumerated() {
        let visible = page.glyphs.filter { !$0.invisible && !$0.ruby && !$0.text.isEmpty }
        for glyph in visible where glyph.text == "図" {
            figureMarks.append((pageIndex, glyph.y))
        }
        let joined = visible.sorted { lhs, rhs in
            if abs(lhs.y - rhs.y) > 2 { return lhs.y > rhs.y }
            return lhs.x < rhs.x
        }.map(\.text).joined()
        if closing == nil, joined.contains("COV_TORTURE_H"), let mark = visible.first(where: { $0.text == "C" }) {
            closing = (pageIndex, mark.y)
        }
    }
    #expect(figureMarks.count >= 2)
    #expect(closing != nil)
    if figureMarks.count >= 2, let closing {
        let figure = figureMarks[1]
        let figureFirst = figure.page < closing.page || (figure.page == closing.page && figure.y > closing.y)
        #expect(figureFirst, "closing paragraph appears before the spanning figure")
    }
}

@Test func tortureAbstractKeepsPageOnOneLine() throws {
    let layout = try layoutManuscript("examples/torture-page-boundary.bch")
    let reconstructed = lines(of: layout.pages[0].glyphs, pageWidth: layout.pageWidth)
    #expect(reconstructed.contains { $0.contains("page") }, "abstract split the word page: \(reconstructed.filter { $0.contains("pag") || $0.contains("ends") })")
}
