import Testing
@testable import BunchouCore

@Test func parseCaseC() throws {
    let src = try String(contentsOfFile: "examples/case-c.txt", encoding: .utf8)
    let ms = try Parser.parse(src)
    #expect(ms.setup.columns == 2)
    #expect(ms.title.title?.contains("IPSJ") == true)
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
    #expect(ms.blocks.contains { if case .figure = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .displayMath = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .references = $0 { return true }; return false })
}

@Test func figurePixels() {
    let px = ImageMetrics.pixels(of: "examples/figure.png")
    #expect(px?.width == 240)
    #expect(px?.height == 120)
}
