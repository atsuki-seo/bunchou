import XCTest
@testable import BunchouCore

final class EnglishHyphenatorTests: XCTestCase {
    func testLongWordHasBreaks() {
        let opts = EnglishHyphenator.Options(enabled: true)
        let breaks = EnglishHyphenator.breakIndices(in: "antidisestablishmentarianism", options: opts)
        XCTAssertGreaterThan(breaks.count, 3)
    }
}