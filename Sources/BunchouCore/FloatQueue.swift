import Foundation

struct HeldFloat: Sendable {
    var kind: FloatKind
    var number: Int
    var span: Bool
    var areas: PlacementSpecifier
    var box: LayoutBox
    var caption: Caption
    var captionHeight: Double
    var callOutPage: Int
    var callOutColumn: Int
    var figure: FigureBlock?
    var table: TableBlock?

    var totalHeight: Double { box.totalHeight + captionHeight + 16 }

    var prefix: String {
        switch kind {
        case .figure: return "図\(number)　"
        case .table: return "表\(number)　"
        }
    }
}

enum FloatQueue {
    /// Same-class FIFO: a later float of `kind` cannot pass an earlier one.
    static func firstPlaceableIndex(
        in queue: [HeldFloat],
        kind: FloatKind,
        where predicate: (HeldFloat) -> Bool
    ) -> Int? {
        for (index, item) in queue.enumerated() where item.kind == kind {
            return predicate(item) ? index : nil
        }
        return nil
    }
}
