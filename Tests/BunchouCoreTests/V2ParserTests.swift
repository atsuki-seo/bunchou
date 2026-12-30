import Foundation
import Testing
@testable import BunchouCore

@Test func v2AlphaPaperSampleParses() throws {
    StyleTestSupport.useReferenceStylesheets()
    let path = "examples/paper-sample.bch"
    let src = try String(contentsOfFile: path, encoding: .utf8)
    var v2 = try Parser.parse(src)
    try StyleResolution.resolve(&v2, cliStyle: nil, configDefaultStyle: nil)
    #expect(v2.setup.style == "article-2col-tight")
    #expect(v2.preambleFlags.paper == false)
    #expect(v2.title.title?.contains("減衰") == true)
    #expect(v2.blocks.contains { if case .displayMath = $0 { return true }; return false })
    #expect(v2.blocks.contains { if case .acknowledgment = $0 { return true }; return false })
    #expect(v2.blocks.contains { if case .references = $0 { return true }; return false })
}

@Test func v2BackMatterAliasNotGenericHeading() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-2col-tight
    title: t
    ---
    == 謝辞

    本文
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard case .acknowledgment = ms.blocks.first else {
        Issue.record("expected acknowledgment from alias")
        return
    }
}

@Test func v2RootPipeTableErrors() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-2col-tight
    title: t
    ---
    | a | b |
    """
    #expect(throws: ParseError.self) { try Parser.parse(src) }
}

@Test func v2InlineParenMath() throws {
    let inlines = try Parser.parseInlines(#" \(\gamma\) "#)
    #expect(inlines.contains { if case .math(let s) = $0 { return s.contains("gamma") }; return false })
}

@Test func caseCMigrated() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/case-c.bch", encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.blocks.contains { if case .table = $0 { return true }; return false })
}

@Test func v2ProfileKeySetsStyle() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = """
    ---
    profile: article-2col-compact
    title: t
    ---
    body
    """
    var ms = try Parser.parse(src)
    #expect(ms.setup.style == "article-2col-compact")
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "article-2col-compact")
}

@Test func v2JournalTightParsesTwoReferenceEntries() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = try String(contentsOfFile: "examples/coverage-journal-tight.bch", encoding: .utf8)
    let ms = try Parser.parse(src)
    let refs = ms.blocks.compactMap { block -> [[Inline]]? in
        if case .references(let entries) = block { return entries }
        return nil
    }
    #expect(refs.count == 1)
    #expect(refs.first?.count == 2)
}