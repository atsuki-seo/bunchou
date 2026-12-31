import Foundation

/// Page and column advance. Line breaking stays in Breaker.
enum Fragmentation {
    struct Advance: Equatable {
        var column: Int
        var startedNewPage: Bool
    }

    static func mustAdvance(cursor: Double, need: Double, limit: Double) -> Bool {
        cursor - need < limit
    }

    static func nextColumn(current: Int, limit: Int) -> Advance {
        let next = current + 1
        if next >= max(limit, 1) {
            return Advance(column: 0, startedNewPage: true)
        }
        return Advance(column: next, startedNewPage: false)
    }
}
