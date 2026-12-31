import Foundation
import Testing
@testable import BunchouCore

@Test func alphaPaperSampleParses() throws {
    StyleTestSupport.useReferenceStylesheets()
    let path = "examples/paper-sample.bch"
    let src = try String(contentsOfFile: path, encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "article-2col-tight")
    #expect(ms.preambleFlags.paper == false)
    #expect(ms.title.title?.contains("減衰") == true)
    #expect(ms.blocks.contains { if case .displayMath = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .acknowledgment = $0 { return true }; return false })
    #expect(ms.blocks.contains { if case .references = $0 { return true }; return false })
}

@Test func backMatterAliasNotGenericHeading() throws {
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

@Test func rootPipeTableErrors() throws {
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

@Test func inlineParenMath() throws {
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

@Test func profileKeySetsStyle() throws {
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

@Test func journalTightParsesTwoReferenceEntries() throws {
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