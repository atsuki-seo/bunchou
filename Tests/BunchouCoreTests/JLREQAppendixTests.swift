import Foundation
import Testing
@testable import BunchouCore

@Test func appendixAClassifiesJapaneseParenthesesAndKana() {
    #expect(Classes.jlreqId(Classes.classify("(", japanese: true)) == "cl-01")
    #expect(Classes.jlreqId(Classes.classify("（", japanese: true)) == "cl-01")
    #expect(Classes.jlreqId(Classes.classify("「", japanese: true)) == "cl-01")
    #expect(Classes.jlreqId(Classes.classify(")", japanese: true)) == "cl-02")
    #expect(Classes.jlreqId(Classes.classify("。", japanese: true)) == "cl-06")
    #expect(Classes.jlreqId(Classes.classify("、", japanese: true)) == "cl-07")
    #expect(Classes.jlreqId(Classes.classify("・", japanese: true)) == "cl-05")
    #expect(Classes.jlreqId(Classes.classify("あ", japanese: true)) == "cl-15")
    #expect(Classes.jlreqId(Classes.classify("ア", japanese: true)) == "cl-16")
    #expect(Classes.jlreqId(Classes.classify("漢", japanese: true)) == "cl-19")
    #expect(Classes.jlreqId(Classes.classify("A", japanese: true)) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify("1", japanese: true)) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify("(", japanese: false)) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify(",", japanese: true, prev: "h", next: " ")) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify(".", japanese: true, prev: "E", next: " ")) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify("[", japanese: true, prev: "。", next: "1")) == "cl-27")
    #expect(Classes.jlreqId(Classes.classify(",", japanese: true, prev: "漢", next: "字")) == "cl-07")
    #expect(Classes.jlreqId(Classes.classify("(", japanese: true, prev: "字", next: "A")) == "cl-01")
}

@Test func latinRunCommaStaysNextToThePrecedingLetter() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-sugaku
    title: latin
    text-align: left
    ---
    Knuth, D. E. and Plass.
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let glyphs = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible }
    guard let h = glyphs.first(where: { $0.text == "h" }),
          let comma = glyphs.first(where: { $0.text == "," }) else {
        Issue.record("missing Latin letters")
        return
    }
    #expect(comma.role == .latinRoman)
    #expect(comma.x > h.x)
    #expect(comma.x - h.x < h.size * 0.7)
}

@Test func longLatinLineBreaksAtSpaces() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-2col-tight
    title: wrap
    text-align: left
    ---
    Breaking paragraphs into lines with a long Latin sentence that must wrap across the column measure without any comma or period marks here
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size < 12 }
    let ys = Set(body.map { Int(($0.y * 2).rounded()) })
    #expect(ys.count >= 2)
    let maxX = body.map { $0.x + $0.size }.max() ?? 0
    #expect(maxX < layout.pageWidth - 20)
}

@Test func representativeTable1PairWidths() {
    #expect(Spacing.glue(.ideograph, .ideograph)?.width == 0)
    #expect(Spacing.glue(.ideograph, .open)?.width == 0.5)
    #expect(Spacing.glue(.close, .ideograph)?.width == 0.5)
    #expect(Spacing.glue(.close, .open)?.width == 0.5)
    #expect(Spacing.glue(.open, .open)?.width == 0)
    #expect(Spacing.glue(.period, .ideograph)?.width == 0.5)
    #expect(Spacing.glue(.comma, .ideograph)?.width == 0.5)
    #expect(Spacing.glue(.middle, .ideograph)?.width == 0.25)
    #expect(Spacing.glue(.ideograph, .western)?.width == 0.25)
}

@Test func table1LineHeadAndLineEndProhibitions() {
    #expect(Spacing.forbidsLineStart(.close))
    #expect(Spacing.forbidsLineStart(.period))
    #expect(Spacing.forbidsLineStart(.comma))
    #expect(!Spacing.forbidsLineStart(.open))
    #expect(Spacing.forbidsLineEnd(.open))
    #expect(!Spacing.forbidsLineEnd(.close))
}
