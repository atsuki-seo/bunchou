import Foundation

final class ListBaselineCursor {
    var y: Double
    init(_ y: Double) { self.y = y }
}

enum ListLayout {
    static func paint(
        _ list: ListBlock,
        left: Double,
        colW: Double,
        cursor: ListBaselineCursor,
        advanceLine: () -> Void,
        fontSize: Double,
        lineH: Double,
        textProfile: TextLayoutProfile,
        language: String,
        hyphen: EnglishHyphenator.Options,
        fonts: FontSetMeasurer?,
        constants: MathConstants,
        measurer: TextMeasuring,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) {
        let itemGap = list.tightness == .loose ? lineH * 0.5 : 0

        for (idx, item) in list.items.enumerated() {
            if idx > 0, itemGap > 0 {
                advanceLine()
                cursor.y -= itemGap
            }
            paintItem(
                item, kind: list.kind, listLeft: left, listW: colW, cursor: cursor, advanceLine: advanceLine,
                fontSize: fontSize, lineH: lineH, textProfile: textProfile, language: language, hyphen: hyphen,
                fonts: fonts, constants: constants, measurer: measurer,
                glyphs: &glyphs, rules: &rules, fills: &fills
            )
        }
    }

    private static func paintItem(
        _ item: ListItem,
        kind: ListKind,
        listLeft: Double,
        listW: Double,
        cursor: ListBaselineCursor,
        advanceLine: () -> Void,
        fontSize: Double,
        lineH: Double,
        textProfile: TextLayoutProfile,
        language: String,
        hyphen: EnglishHyphenator.Options,
        fonts: FontSetMeasurer?,
        constants: MathConstants,
        measurer: TextMeasuring,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) {
        let hang = hangWidth(kind: kind, marker: item.marker, fontSize: fontSize, language: language, measurer: measurer)
        let textX = listLeft + hang
        let textW = listW - hang

        if kind == .description, case .term(let termInlines) = item.marker {
            advanceLine()
            placeParagraph(
                termInlines, x: listLeft, width: listW, firstLineOnCurrent: true, cursor: cursor, advanceLine: advanceLine,
                fontSize: fontSize, textProfile: textProfile, hyphen: hyphen, fonts: fonts, constants: constants,
                measurer: measurer, glyphs: &glyphs, rules: &rules, fills: &fills
            )
        } else {
            advanceLine()
            let label = markerLabel(kind: kind, marker: item.marker, language: language)
            Typesetter.place(label, x: listLeft, y: cursor.y, size: fontSize, measurer: measurer, into: &glyphs)
        }

        for (bi, block) in item.blocks.enumerated() {
            switch block {
            case .paragraph(let inlines, _):
                let sameY = kind != .description && bi == 0
                placeParagraph(
                    inlines, x: textX, width: textW, firstLineOnCurrent: sameY, cursor: cursor, advanceLine: advanceLine,
                    fontSize: fontSize, textProfile: textProfile, hyphen: hyphen, fonts: fonts, constants: constants,
                    measurer: measurer, glyphs: &glyphs, rules: &rules, fills: &fills
                )
            case .list(let nested):
                paint(
                    nested, left: textX, colW: textW,
                    cursor: cursor, advanceLine: advanceLine, fontSize: fontSize, lineH: lineH, textProfile: textProfile,
                    language: language, hyphen: hyphen, fonts: fonts, constants: constants, measurer: measurer,
                    glyphs: &glyphs, rules: &rules, fills: &fills
                )
            case .displayMath(let dm):
                advanceLine()
                let box: MathBox
                if let fonts {
                    box = MathLayout.box(dm.source, style: .display, size: fontSize, fonts: fonts, constants: constants)
                } else {
                    box = MathBox(width: 0, height: fontSize, depth: 0, italic: 0, draws: [], fills: [])
                }
                Typesetter.paintMath(box, x: textX, y: cursor.y, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                cursor.y -= box.depth + 4
            default:
                break
            }
        }
    }

    private static func placeParagraph(
        _ inlines: [Inline],
        x: Double,
        width: Double,
        firstLineOnCurrent: Bool,
        cursor: ListBaselineCursor,
        advanceLine: () -> Void,
        fontSize: Double,
        textProfile: TextLayoutProfile,
        hyphen: EnglishHyphenator.Options,
        fonts: FontSetMeasurer?,
        constants: MathConstants,
        measurer: TextMeasuring,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) {
        let items = Typesetter.buildItems(
            inlines, size: fontSize, measurer: measurer, fonts: fonts,
            constants: constants, indent: false, textProfile: textProfile, hyphen: hyphen
        )
        let solved = Breaker.solve(items, lineWidth: width)
        let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
        for (li, br) in breaks.enumerated() {
            if li > 0 || !firstLineOnCurrent {
                advanceLine()
            }
            Typesetter.placeLine(
                items, br, x: x, y: cursor.y, width: width, size: fontSize,
                measurer: measurer, into: &glyphs, rules: &rules, fills: &fills
            )
        }
    }

    static func hangWidth(kind: ListKind, marker: ListMarker, fontSize: Double, language: String, measurer: TextMeasuring) -> Double {
        switch kind {
        case .description:
            return fontSize * 2
        case .itemize, .enumerate:
            let label = markerLabel(kind: kind, marker: marker, language: language)
            let w = Typesetter.width(of: label, size: fontSize, measurer: measurer)
            return max(w + fontSize * 0.5, fontSize * 2)
        }
    }

    static func markerLabel(kind: ListKind, marker: ListMarker, language: String) -> String {
        switch kind {
        case .itemize:
            if language.lowercased().hasPrefix("en") { return "•" }
            return "・"
        case .enumerate:
            if case .ordinal(let n) = marker { return "\(n)." }
            return "1."
        case .description:
            return ""
        }
    }
}