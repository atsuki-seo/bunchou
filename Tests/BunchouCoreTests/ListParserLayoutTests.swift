import Foundation
import Testing
@testable import BunchouCore

private func parse(_ body: String) throws -> Manuscript {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-2col-tight
    title: t
    ---
    \(body)
    """
    return try Parser.parse(src)
}

private func layoutManuscript(_ src: String) throws -> LayoutResult {
    StyleTestSupport.useReferenceStylesheets()
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw ParseError.message("fonts missing")
    }
    return try Typesetter.layout(ms, fonts: fonts)
}

private struct PagedGlyph {
    var page: Int
    var glyph: PlacedGlyph
}

private func visibleGlyphs(_ layout: LayoutResult) -> [PagedGlyph] {
    layout.pages.enumerated().flatMap { page, placed in
        placed.glyphs
            .filter { !$0.invisible && !$0.ruby && !$0.text.isEmpty }
            .map { PagedGlyph(page: page, glyph: $0) }
    }
}

private struct GlyphLine {
    var page: Int
    var y: Double
    var glyphs: [PlacedGlyph]
    var text: String { glyphs.map(\.text).joined() }
    var xMin: Double { glyphs.map(\.x).min() ?? 0 }
}

private func lines(of glyphs: [PagedGlyph]) -> [GlyphLine] {
    var grouped: [GlyphLine] = []
    for item in glyphs.sorted(by: {
        if $0.page != $1.page { return $0.page < $1.page }
        return $0.glyph.y == $1.glyph.y ? $0.glyph.x < $1.glyph.x : $0.glyph.y > $1.glyph.y
    }) {
        if let idx = grouped.firstIndex(where: { $0.page == item.page && abs($0.y - item.glyph.y) < 0.6 }) {
            grouped[idx].glyphs.append(item.glyph)
            grouped[idx].glyphs.sort { $0.x < $1.x }
        } else {
            grouped.append(GlyphLine(page: item.page, y: item.glyph.y, glyphs: [item.glyph]))
        }
    }
    return grouped
}

@Test func parseItemizeAndEnumerateBlocks() throws {
    let ms = try parse("""
    - alpha
    1. bravo
    """)
    #expect(ms.blocks.count == 2)
    guard case .list(let a) = ms.blocks[0] else { Issue.record("itemize"); return }
    #expect(a.kind == .itemize)
    guard case .list(let b) = ms.blocks[1] else { Issue.record("enumerate"); return }
    #expect(b.kind == .enumerate)
    guard case .ordinal(1) = b.items.first?.marker else { Issue.record("ordinal"); return }
}

@Test func parseNestedListInItem() throws {
    let ms = try parse("""
    - parent
      - child
    """)
    guard case .list(let list) = ms.blocks.first else { Issue.record("list"); return }
    #expect(list.items.count == 1)
    let nested = list.items[0].blocks.compactMap { block -> ListBlock? in
        if case .list(let l) = block { return l }
        return nil
    }
    #expect(nested.count == 1)
    #expect(nested[0].kind == .itemize)
}

@Test func parseTightLooseContinuationAndDescription() throws {
    let tight = try parse("""
    - alpha
    - bravo
    """)
    guard case .list(let tightList) = tight.blocks.first else { Issue.record("tight"); return }
    #expect(tightList.tightness == .tight)

    let loose = try parse("""
    - alpha

    - bravo
    """)
    guard case .list(let looseList) = loose.blocks.first else { Issue.record("loose"); return }
    #expect(looseList.tightness == .loose)

    let cont = try parse("""
    - alpha

      continuation
    """)
    guard case .list(let contList) = cont.blocks.first else { Issue.record("cont"); return }
    #expect(contList.items[0].blocks.count == 2)

    let desc = try parse("""
    term
    : definition
    """)
    guard case .list(let descList) = desc.blocks.first else { Issue.record("desc"); return }
    #expect(descList.kind == .description)
}

@Test func referencesCollectorBeatsEnumerateList() throws {
    StyleTestSupport.useReferenceStylesheets()
    let ms = try Parser.parse("""
    ---
    profile: article-2col-tight
    title: t
    ---
    == 参考文献

    1. Knuth, TeXbook
    """)
    let refs = ms.blocks.compactMap { block -> [[Inline]]? in
        if case .references(let r) = block { return r }
        return nil
    }
    #expect(refs.count == 1)
    #expect(refs.first?.count == 1)
    #expect(ms.blocks.contains { if case .list = $0 { return true }; return false } == false)
}

@Test func listHangingIndentAndNestedMarkerInLayout() throws {
    let src = try String(contentsOfFile: "examples/coverage-lists.bch", encoding: .utf8)
    let layoutLines = lines(of: visibleGlyphs(try layoutManuscript(src)))
    guard let hang = layoutLines.first(where: { $0.text.contains("COV_LIST_JA_HANG") }),
          let hangText = hang.glyphs.first(where: { $0.text == "C" })
    else {
        Issue.record("hang line")
        return
    }
    let hangWrap = layoutLines.filter { $0.text.contains("COV_LIST_JA_WRAP") }
    #expect(!hangWrap.isEmpty)
    if let wrap = hangWrap.first {
        let wrapGlyphs = wrap.glyphs.filter { $0.x >= hangText.x - 20 }
        let wrapStart = wrapGlyphs.min { $0.x < $1.x }
        #expect(wrapStart != nil)
        if let wrapStart {
            #expect(wrapStart.x >= hangText.x - 1.5)
        }
        #expect(wrap.page > hang.page || wrap.y < hang.y - 4)
    }

    guard let parent = layoutLines.first(where: { $0.text.contains("COV_LIST_NESTED") && !$0.text.contains("CHILD") }) else {
        Issue.record("nested parent")
        return
    }
    guard let child = layoutLines.first(where: { $0.text.contains("COV_LIST_NESTED_CHILD") }) else {
        Issue.record("nested child")
        return
    }
    guard let parentMark = parent.glyphs.first(where: { $0.text == "・" }),
          let childMark = child.glyphs.first(where: { $0.text == "・" }),
          let parentText = parent.glyphs.first(where: { $0.x > parentMark.x + 1 })
    else {
        Issue.record("nested markers")
        return
    }
    #expect(childMark.x > parentMark.x + 8)
    #expect(abs(childMark.x - parentText.x) < 3)
}

@Test func listWrapKeepsKinsokuAndHangingIndent() throws {
    let src = try String(contentsOfFile: "examples/coverage-lists.bch", encoding: .utf8)
    let layoutLines = lines(of: visibleGlyphs(try layoutManuscript(src)))
    guard let kinsoku = layoutLines.first(where: { $0.text.contains("COV_LIST_JA_KINSOKU") }),
          let kinsokuText = kinsoku.glyphs.first(where: { $0.text == "C" })
    else {
        Issue.record("kinsoku line")
        return
    }
    guard let kinsokuIndex = layoutLines.firstIndex(where: { $0.text.contains("COV_LIST_JA_KINSOKU") }),
          kinsokuIndex + 1 < layoutLines.count
    else {
        Issue.record("kinsoku wrap")
        return
    }
    let wrap = layoutLines[kinsokuIndex + 1]
    let wrapGlyphs = wrap.glyphs.filter { $0.x >= kinsokuText.x - 20 }
    #expect(!wrapGlyphs.isEmpty)
    let wrapStart = wrapGlyphs.min { $0.x < $1.x }
    #expect(wrap.page > kinsoku.page || wrap.y < kinsoku.y - 4)
    if let wrapStart {
        #expect(wrapStart.x >= kinsokuText.x - 1.5)
        #expect(wrapStart.text != "。")
        #expect(wrapStart.text != "、")
    }
}

@Test func verticalManuscriptParsesEmbeddedList() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/coverage-vertical.bch", encoding: .utf8)
    let ms = try Parser.parse(src)
    #expect(ms.blocks.contains { block in
        if case .list(let l) = block {
            return l.items.contains { $0.blocks.contains { if case .paragraph(let i, _) = $0 {
                return i.contains { inline in
                    if case .text(let t) = inline { return t.contains("COV_VERT_LIST") }
                    return false
                }
            }; return false } }
        }
        return false
    })
}
