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
    #expect(Spacing.forbidsLineStart(.smallKana))
    #expect(Spacing.forbidsLineStart(.warichuClose))
    #expect(!Spacing.forbidsLineStart(.open))
    #expect(Spacing.forbidsLineEnd(.open))
    #expect(Spacing.forbidsLineEnd(.warichuOpen))
    #expect(!Spacing.forbidsLineEnd(.close))
}

@Test func kihonHanmenSecondLineHoldsFortyThreeEm() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-sugaku
    title: JLREQ measure
    text-align: left
    ---
    漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢漢。
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    let ys = Array(Set(body.map { ($0.y * 2).rounded() / 2 })).sorted(by: >)
    #expect(ys.count >= 2)
    let second = body.filter { abs($0.y - ys[1]) < 0.2 && $0.text == "漢" }
    #expect(second.count == 43)
}

@Test func justifyLastLineStaysSolidAndShort() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/justify-adjust.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    let ys = Array(Set(body.map { ($0.y * 2).rounded() / 2 })).sorted(by: >)
    #expect(ys.count >= 2)
    let first = body.filter { abs($0.y - ys[0]) < 0.2 }.sorted { $0.x < $1.x }
    let last = body.filter { abs($0.y - ys[ys.count - 1]) < 0.2 }.sorted { $0.x < $1.x }
    guard let firstStart = first.first, let firstEnd = first.last, let lastStart = last.first, let lastEnd = last.last else {
        Issue.record("missing justify lines")
        return
    }
    let origin = lastStart.x
    let measure = firstStart.size * 43
    #expect(firstEnd.x + firstEnd.size > origin + measure - firstStart.size)
    #expect(abs(lastStart.x - origin) < 0.4)
    #expect(lastEnd.x + lastEnd.size < origin + measure - lastStart.size)
    guard let han = last.first(where: { $0.text == "漢" }),
          let ji = last.first(where: { $0.text == "字" && $0.x > han.x }) else {
        Issue.record("missing last-line ideographs")
        return
    }
    #expect(abs((ji.x - han.x) - han.size) < 0.4)
}

@Test func paragraphAfterHeadingStartsFlush() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-sugaku
    title: JLREQ measure
    text-align: left
    ---
    = 大見出しの測定

    本文に合印[^n1]を置く。

    == 中見出しの測定

    続く本文。

    [^n1]: 脚注の本文。
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    guard let first = body.first(where: { $0.text == "本" }),
          let later = body.first(where: { $0.text == "続" }) else {
        Issue.record("missing heading-note body glyphs")
        return
    }
    #expect(abs(first.x - later.x) < 0.2)
}

@Test func groupRubyBasesShareOneLine() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/ruby-group-break.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    guard let han = body.last(where: { $0.text == "漢" }),
          let ji = body.first(where: { $0.text == "字" }) else {
        Issue.record("missing group ruby bases")
        return
    }
    #expect(abs(han.y - ji.y) < 0.2)
}

@Test func monoRubyStaysWithItsBaseOnWrap() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/ruby-mono-break.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let glyphs = layout.pages[0].glyphs.filter { !$0.invisible }
    let han = glyphs.filter { !$0.ruby && $0.text == "漢" && $0.size > 9 && $0.size < 12 }
    let lineYs = Set(han.map { ($0.y * 10).rounded() / 10 })
    guard let rubyKa = glyphs.first(where: { $0.ruby && $0.text == "か" }),
          let rubyN = glyphs.first(where: { $0.ruby && $0.text == "ん" }),
          let ji = glyphs.first(where: { !$0.ruby && $0.text == "字" }),
          let base = han.filter({ abs($0.y - ji.y) < 0.2 && $0.x < ji.x }).max(by: { $0.x < $1.x })
    else {
        Issue.record("missing mono ruby pair")
        return
    }
    #expect(lineYs.count >= 2)
    #expect(rubyKa.y > base.y)
    #expect(rubyN.y > base.y)
    #expect(abs(rubyKa.x - base.x) < 12)
    #expect(abs(ji.y - base.y) < 0.2)
    #expect(base.y < (han.map(\.y).max() ?? base.y) - 1)
}

@Test func verticalKanjiCommaAndMiddleStaySolid() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    func glyphs(_ path: String) throws -> [PlacedGlyph] {
        let src = try String(contentsOfFile: path, encoding: .utf8)
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        return try Typesetter.layout(ms, fonts: fonts).pages[0].glyphs.filter { !$0.invisible && $0.size > 9 }
    }
    let comma = try glyphs("fixtures/jlreq/vertical-kanji-comma.bch")
    guard let mark = comma.first(where: { $0.text == "、" }),
          let next = comma.first(where: { $0.text == "四" }) else {
        Issue.record("missing vertical comma pair")
        return
    }
    #expect(abs((mark.y - next.y) / 10.5 - 0.5) < 0.08)
    let middle = try glyphs("fixtures/jlreq/vertical-kanji-middle.bch")
    guard let before = middle.first(where: { $0.text == "〇" }),
          let dot = middle.first(where: { $0.text == "・" }),
          let after = middle.first(where: { $0.text == "三" }) else {
        Issue.record("missing vertical middle pair")
        return
    }
    #expect(abs((before.y - dot.y) / 10.5 - 1.0) < 0.08)
    #expect(abs((dot.y - after.y) / 10.5 - 0.5) < 0.08)
}

@Test func hyphenWidthsAndPrincipleAkiMatchJlreq() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/hyphen-aki.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages.flatMap(\.glyphs).filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    func pair(_ before: String, _ after: String) -> (PlacedGlyph, PlacedGlyph)? {
        for (a, b) in zip(body, body.dropFirst()) where a.text == before && b.text == after && abs(a.y - b.y) < 0.2 {
            return (a, b)
        }
        return nil
    }
    guard let solid = pair("‐", "漢"),
          let open = pair("‐", "「"),
          let middle = pair("‐", "・"),
          let en = pair("–", "漢"),
          let dbl = pair("゠", "漢"),
          let wave = pair("〜", "漢") else {
        Issue.record("missing hyphen pairs")
        return
    }
    #expect(abs((solid.1.x - solid.0.x) / 10.5 - 0.25) < 0.08)
    #expect(abs((open.1.x - open.0.x) / 10.5 - 0.25) < 0.08)
    #expect(abs((middle.1.x - middle.0.x) / 10.5 - 0.25) < 0.08)
    #expect(abs((en.1.x - en.0.x) / 10.5 - 0.5) < 0.08)
    #expect(abs((dbl.1.x - dbl.0.x) / 10.5 - 0.5) < 0.08)
    #expect(abs((wave.1.x - wave.0.x) / 10.5 - 1.0) < 0.08)
}

@Test func divideMarksStayFullwidth() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/divide-width.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    guard let question = body.first(where: { $0.text == "？" }),
          let afterQuestion = body.first(where: { $0.text == "漢" && $0.x > question.x }),
          let bang = body.first(where: { $0.text == "！" }),
          let beforeBang = body.last(where: { $0.text == "字" && $0.x < bang.x }) else {
        Issue.record("missing divide marks")
        return
    }
    #expect(abs((afterQuestion.x - question.x) / 10.5 - 1.0) < 0.08)
    #expect(abs((bang.x - beforeBang.x) / 10.5 - 1.0) < 0.08)
}

@Test func wrapOpeningBracketStartsTentsuki() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "fixtures/jlreq/line-head-open.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let body = layout.pages[0].glyphs.filter { !$0.ruby && !$0.invisible && $0.size > 9 && $0.size < 12 }
    let lines = Dictionary(grouping: body, by: { ($0.y * 10).rounded() / 10 })
    let ordered = lines.keys.sorted(by: >)
    guard ordered.count >= 2,
          let first = lines[ordered[0]]?.min(by: { $0.x < $1.x }),
          let wrap = lines[ordered[1]]?.min(by: { $0.x < $1.x }) else {
        Issue.record("missing wrap line")
        return
    }
    let origin = first.x - 10.5
    #expect(wrap.text == "「")
    #expect(abs((wrap.x - origin) / 10.5 + 0.5) < 0.08)
}
