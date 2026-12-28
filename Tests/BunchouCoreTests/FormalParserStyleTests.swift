import Testing
@testable import BunchouCore

private func preambleWithoutStyle(rng: inout UInt64) -> String {
    let keys = ["abstract", "keywords"]
    var front: [String] = []
    var used = Set<String>()
    rng = rng &* 6364136223846793005 &+ 1
    let count = 1 + Int(rng % 3)
    for j in 0..<count {
        rng = rng &* 6364136223846793005 &+ 1
        let key = keys[Int(rng % UInt64(keys.count))]
        if used.contains(key) { continue }
        used.insert(key)
        front.append("\(key): generated-\(j)-\(rng % 1000)")
    }
    return StyleTestSupport.v2Manuscript(profile: nil, title: "t", extraFrontMatter: front, abstract: nil, body: "= 見出し\n\n本文")
}

@Test func formalParserAllowsMissingStyleBeforeResolve() throws {
    var rng: UInt64 = 0xB0B0
    for _ in 0..<300 {
        let src = preambleWithoutStyle(rng: &rng)
        _ = try Parser.parse(src)
    }
}

@Test func formalResolveAppliesUADefaultWhenStyleOmitted() throws {
    StyleTestSupport.useReferenceStylesheets()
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

@Test func formalResolveAcceptsMinimalArticle2colTightWithStyle() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.v2Manuscript(profile: "article-2col-tight", title: "例", body: "本文")
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    #expect(ms.setup.style == "article-2col-tight")
}