import Testing
@testable import BunchouCore

private func preambleWithoutStyle(rng: inout UInt64) -> String {
    let keys = ["title", "author", "abstract", "keywords", "columns"]
    var lines: [String] = []
    rng = rng &* 6364136223846793005 &+ 1
    let count = 1 + Int(rng % 4)
    for j in 0..<count {
        rng = rng &* 6364136223846793005 &+ 1
        let key = keys[Int(rng % UInt64(keys.count))]
        lines.append("\(key): generated-\(j)-\(rng % 1000)")
    }
    lines.append("# 見出し")
    lines.append("本文")
    return lines.joined(separator: "\n")
}

@Test func formalParserAllowsMissingStyleBeforeResolve() throws {
    var rng: UInt64 = 0xB0B0
    for _ in 0..<300 {
        let src = preambleWithoutStyle(rng: &rng)
        _ = try Parser.parse(src)
    }
}

@Test func formalResolveAppliesUADefaultWhenStyleOmitted() throws {
    var rng: UInt64 = 0xB0B0
    for _ in 0..<300 {
        let src = preambleWithoutStyle(rng: &rng)
        var ms = try Parser.parse(src)
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
        #expect(ms.setup.style.isEmpty)
        #expect(ms.setup.columns == 1)
        #expect(ms.setup.marginTopMM == 25)
    }
}

@Test func formalResolveAcceptsMinimalJournalWithStyle() throws {
    let src = """
    style: journal-2col
    title: 例
    abstract: 概要
    本文
    """
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "journal-2col")
}