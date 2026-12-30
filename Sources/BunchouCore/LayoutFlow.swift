import Foundation

/// Shared progression context for inline measure, column state, and line placement dispatch.
struct LayoutFlow {
    let progression: BlockProgression
    let kihon: KihonFrame
    let pageW: Double
    let pageH: Double
    let cols: Int
    let columnGap: Double
    /// Horizontal: column width. Vertical: line measure (kihon height) for breaking.
    let lineMeasure: Double
    /// Horizontal: line height. Vertical: column pitch.
    let linePitch: Double

    struct ColumnState {
        var col: Int = 0
        /// Horizontal: baseline Y from top. Vertical: top Y of current inline position.
        var inlineY: Double = 0
    }

    static func horizontal(
        kihon: KihonFrame,
        pageW: Double,
        pageH: Double,
        cols: Int,
        columnGap: Double,
        colW: Double,
        lineH: Double,
        startY: Double
    ) -> (LayoutFlow, ColumnState) {
        let flow = LayoutFlow(
            progression: .horizontal,
            kihon: kihon,
            pageW: pageW,
            pageH: pageH,
            cols: cols,
            columnGap: columnGap,
            lineMeasure: colW,
            linePitch: lineH
        )
        return (flow, ColumnState(col: 0, inlineY: startY))
    }

    static func vertical(
        kihon: KihonFrame,
        pageW: Double,
        pageH: Double,
        cols: Int,
        columnGap: Double,
        lineMeasure: Double,
        columnPitch: Double,
        startY: Double
    ) -> (LayoutFlow, ColumnState) {
        let flow = LayoutFlow(
            progression: .vertical,
            kihon: kihon,
            pageW: pageW,
            pageH: pageH,
            cols: cols,
            columnGap: columnGap,
            lineMeasure: lineMeasure,
            linePitch: columnPitch
        )
        return (flow, ColumnState(col: 0, inlineY: startY))
    }

    func colLeft(_ c: Int) -> Double {
        let span = kihon.right - kihon.left - columnGap * Double(max(cols, 1) - 1)
        let colW = span / Double(max(cols, 1))
        return kihon.left + Double(c) * (colW + columnGap)
    }

    /// Vertical line slots that fit in one page column at `linePitch`.
    func verticalLinesPerPageColumn() -> Int {
        let span = kihon.right - kihon.left - columnGap * Double(max(cols, 1) - 1)
        let colW = span / Double(max(cols, 1))
        return max(1, Int((colW / max(linePitch, 0.1)).rounded(.down)))
    }

    /// Vertical slots on one sheet: page columns times lines in each column.
    func verticalSlotCount() -> Int {
        max(1, cols) * verticalLinesPerPageColumn()
    }

    func colCenterX(_ c: Int) -> Double {
        let cap = verticalLinesPerPageColumn()
        let pageCol = min(max(c, 0) / cap, max(cols, 1) - 1)
        let lineInCol = max(c, 0) % cap
        let span = kihon.right - kihon.left - columnGap * Double(max(cols, 1) - 1)
        let colW = span / Double(max(cols, 1))
        let pageColRight = kihon.right - Double(pageCol) * (colW + columnGap)
        return pageColRight - Double(lineInCol) * linePitch - linePitch / 2
    }

    func columnStep() -> Double { linePitch }

    /// Block-axis consumption in vertical flow (progression toward the trim left).
    mutating func consumeBlockAxis(width: Double, state: inout ColumnState) -> Int {
        guard progression == .vertical else { return 0 }
        let steps = max(1, Int((max(width, linePitch) / columnStep()).rounded(.up)))
        for _ in 0..<steps {
            state.col += 1
        }
        return steps
    }
}

enum LayoutLineDispatch {
    static func placeLine(
        progression: BlockProgression,
        items: [BoxItem],
        br: LineBreak,
        horizontalX: Double,
        horizontalY: Double,
        horizontalWidth: Double,
        verticalColumnX: Double,
        verticalYTop: Double,
        verticalLineMeasure: Double,
        size: Double,
        align: TextAlign,
        textProfile: TextLayoutProfile,
        fonts: FontSetMeasurer?,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) {
        switch progression {
        case .horizontal:
            Typesetter.placeLine(
                items, br, x: horizontalX, y: horizontalY, width: horizontalWidth, size: size, align: align,
                measurer: measurer, into: &glyphs, rules: &rules, fills: &fills
            )
        case .vertical:
            _ = Typesetter.placeLineVertical(
                items, br, columnX: verticalColumnX, yTop: verticalYTop, lineMeasure: verticalLineMeasure,
                size: size, align: align, textProfile: textProfile, fonts: fonts, measurer: measurer,
                into: &glyphs, rules: &rules, fills: &fills
            )
        }
    }
}