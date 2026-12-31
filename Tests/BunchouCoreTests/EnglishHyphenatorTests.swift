import Testing
@testable import BunchouCore

@Test func longWordHasBreaks() {
    let opts = EnglishHyphenator.Options(enabled: true)
    let breaks = EnglishHyphenator.breakIndices(in: "antidisestablishmentarianism", options: opts)
    #expect(breaks.count > 3)
}
