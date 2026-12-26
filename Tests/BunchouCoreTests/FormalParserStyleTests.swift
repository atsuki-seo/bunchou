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

@Test func formalParserRejectsMissingStyle() {
    var rng: UInt64 = 0xB0B0
    for _ in 0..<300 {
        let src = preambleWithoutStyle(rng: &rng)
        #expect(throws: ParseError.self) {
            try Parser.parse(src)
        }
    }
}

@Test func formalParserAcceptsMinimalJournalWithStyle() throws {
    let src = """
    style: journal
    title: 例
    abstract: 概要
    本文
    """
    _ = try Parser.parse(src)
}