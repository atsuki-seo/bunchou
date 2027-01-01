import Foundation

enum VerticalEmbeddedPlacer {
    struct Placed {
        var glyphs: [PlacedGlyph]
        var rules: [PlacedRule]
        var fills: [PlacedFill]
        var images: [PlacedImage]
        var blockWidth: Double
        var blockHeight: Double
    }

    static func place(
        _ fragment: EmbeddedHorizontalLayout.Fragment,
        kihon: KihonFrame,
        columnPitch: Double,
        col: Int,
        inlineY: Double,
        colCenterX: (Int) -> Double,
        pad: Double = 8
    ) -> Placed {
        let need = fragment.height + pad * 2
        let anchorRight = colCenterX(col) + columnPitch * 0.55
        let xRight = min(kihon.right, anchorRight)
        let xLeft = max(kihon.left, xRight - fragment.width)
        let yTop = inlineY - pad
        let box = EmbeddedHorizontalLayout.bboxForExport(
            glyphs: fragment.glyphs, rules: fragment.rules, fills: fragment.fills, images: fragment.images
        )
        let dy = yTop - box.maxY
        let dx = xLeft - box.minX
        let glyphs = fragment.glyphs.map { g -> PlacedGlyph in
            var c = g
            c.x += dx
            c.y += dy
            c.clip = g.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            return c
        }
        let rules = fragment.rules.map { r -> PlacedRule in
            var copy = r
            copy.x1 += dx
            copy.x2 += dx
            copy.y += dy
            if let y2 = r.y2 { copy.y2 = y2 + dy }
            copy.clip = r.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            return copy
        }
        let fills = fragment.fills.map { f in
            PlacedFill(
                points: f.points.map { (x: $0.x + dx, y: $0.y + dy) },
                paint: f.paint,
                clip: f.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            )
        }
        let images = fragment.images.map { im in
            PlacedImage(path: im.path, x: im.x + dx, y: im.y + dy, width: im.width, height: im.height, pdf: im.pdf)
        }
        return Placed(glyphs: glyphs, rules: rules, fills: fills, images: images, blockWidth: fragment.width, blockHeight: need)
    }

    struct ApplyResult {
        var glyphs: [PlacedGlyph]
        var rules: [PlacedRule]
        var fills: [PlacedFill]
        var images: [PlacedImage]
        var flushPage: Bool
    }

    static func apply(
        _ placed: Placed,
        flow: inout LayoutFlow,
        colState: inout LayoutFlow.ColumnState,
        cols: Int,
        top: Double,
        bottomLimit: Double
    ) -> ApplyResult {
        var flush = false
        let slotLimit = flow.verticalSlotCount()
        if colState.inlineY - placed.blockHeight < bottomLimit {
            colState.col += 1
            if colState.col >= slotLimit {
                flush = true
                colState.col = 0
            }
            colState.inlineY = top
        }
        let extra = flow.consumeBlockAxis(width: placed.blockWidth, state: &colState)
        if extra > 0, colState.col >= slotLimit {
            flush = true
            colState.col = 0
            colState.inlineY = top
        }
        colState.inlineY -= placed.blockHeight
        return ApplyResult(
            glyphs: placed.glyphs,
            rules: placed.rules,
            fills: placed.fills,
            images: placed.images,
            flushPage: flush
        )
    }
}

func verticalComposeEmbedded(
    _ blocks: [Block],
    lineMeasure: Double,
    manuscript: Manuscript,
    fonts: FontSetMeasurer?,
    measurer: TextMeasuring,
    options: LayoutOptions,
    eqNo: inout Int
) throws -> EmbeddedHorizontalLayout.Fragment {
    try EmbeddedHorizontalLayout.compose(
        blocks: blocks,
        measureWidth: lineMeasure,
        manuscript: manuscript,
        fonts: fonts,
        measurer: measurer,
        options: options,
        eqNo: &eqNo
    )
}

extension Typesetter {
    static func placeVerticalGlyph(
        _ text: String,
        x: Double,
        y: Double,
        size: Double,
        textProfile: TextLayoutProfile,
        fonts: FontSetMeasurer?,
        measurer: TextMeasuring,
        role: FontRole = .jpSerif,
        into glyphs: inout [PlacedGlyph]
    ) {
        guard let scalar = text.unicodeScalars.first else { return }
        let r: FontRole = Classes.usesJapaneseFont(scalar) ? (role == .jpSans ? .jpSans : .jpSerif) : .latinRoman
        let orient = VerticalTypography.orientation(for: scalar, profile: textProfile)
        let rot = VerticalTypography.rotationDegrees(for: orient)
        _ = VerticalTypography.shapedAdvance(scalar, size: size, role: r, fonts: fonts, upright: orient == .upright)
        glyphs.append(PlacedGlyph(text: text, x: x, y: y, size: size, ruby: false, role: r, rotationDeg: rot))
    }

    static func placeLineVertical(
        _ items: [BoxItem],
        _ br: LineBreak,
        columnX: Double,
        yTop: Double,
        lineMeasure: Double,
        size: Double,
        align: TextAlign,
        textProfile: TextLayoutProfile,
        fonts: FontSetMeasurer?,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) -> Double {
        guard br.end >= br.start, br.start < items.count else { return 0 }
        var natural = 0.0
        var stretch = 0.0
        var shrink = 0.0
        let end = min(br.end, items.count - 1)
        for i in br.start...end {
            natural += items[i].width
            stretch += items[i].stretch
            shrink += items[i].shrink
        }
        var ratio = 0.0
        if align == .justify {
            if natural < lineMeasure, stretch > 0 { ratio = (lineMeasure - natural) / stretch }
            if natural > lineMeasure, shrink > 0 { ratio = (lineMeasure - natural) / shrink }
        }
        var cy = yTop
        if align == .center {
            cy = yTop - max(0, (lineMeasure - natural) / 2)
        } else if align == .right {
            cy = yTop - max(0, lineMeasure - natural)
        }
        let lineStart = cy
        var prevSideways = false
        var trailingFill = 0.0
        let uprightClearance = size * 0.88
        for i in br.start...end {
            let it = items[i]
            if it.kind == .glue {
                var g = it.width
                if ratio >= 0 { g += ratio * it.stretch } else { g += ratio * it.shrink }
                cy -= g
                if it.width == 0, it.stretch >= 10000 { trailingFill += g }
            } else if it.kind == .box, let g = it.glyph, let digits = g.tatechuyoko {
                if prevSideways { cy -= uprightClearance }
                prevSideways = true
                let halfW = size * 0.45
                var hx = columnX - halfW
                let hy = cy - size * 0.35
                for ch in digits {
                    glyphs.append(PlacedGlyph(text: String(ch), x: hx, y: hy, size: size * 0.85, ruby: false, role: .jpSerif, rotationDeg: 0))
                    hx += size * 0.55
                }
                cy -= it.width
            } else if it.kind == .box, let g = it.glyph, g.math != nil {
                if prevSideways { cy -= uprightClearance }
                prevSideways = false
                paintMath(g.math!, x: columnX - g.math!.width / 2, y: cy - g.math!.height, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                cy -= it.width
            } else if it.kind == .box, let g = it.glyph, g.warichuUpper != nil || g.warichuLower != nil {
                if prevSideways { cy -= uprightClearance }
                prevSideways = true
                let upper = g.warichuUpper ?? ""
                let lower = g.warichuLower ?? ""
                let rowSize = size * 0.48
                let colCount = max(upper.count, lower.count, 1)
                var uy = cy
                var ly = cy
                let side = size * 0.58
                for c in 0..<colCount {
                    if c < upper.count {
                        let ch = String(upper[upper.index(upper.startIndex, offsetBy: c)])
                        placeVerticalGlyph(
                            ch, x: columnX + side, y: uy, size: rowSize, textProfile: textProfile,
                            fonts: fonts, measurer: measurer, into: &glyphs
                        )
                        uy -= rowSize * 1.08
                    }
                    if c < lower.count {
                        let ch = String(lower[lower.index(lower.startIndex, offsetBy: c)])
                        placeVerticalGlyph(
                            ch, x: columnX - side, y: ly, size: rowSize, textProfile: textProfile,
                            fonts: fonts, measurer: measurer, into: &glyphs
                        )
                        ly -= rowSize * 1.08
                    }
                }
                let verticalStride = max(it.width, Double(colCount) * rowSize * 1.08, size * 1.22)
                cy -= verticalStride
            } else if it.kind == .box, let g = it.glyph, g.text.isEmpty, g.math == nil, g.warichuUpper == nil, g.warichuLower == nil, g.tatechuyoko == nil {
                cy -= it.width
            } else if it.kind == .box, let g = it.glyph, !g.text.isEmpty {
                let gx = columnX + g.offsetEm * size
                let r: FontRole = Classes.usesJapaneseFont(g.text.unicodeScalars.first ?? " ") ? .jpSerif : .latinRoman
                let orient = VerticalTypography.orientation(for: g.text.unicodeScalars.first!, profile: textProfile)
                let rot = VerticalTypography.rotationDegrees(for: orient)
                if orient == .upright, prevSideways {
                    cy -= uprightClearance
                }
                prevSideways = orient == .sidewaysClockwise || g.note
                if g.note {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx + size * 0.35, y: cy, size: size * 0.6, ruby: false, role: r, rotationDeg: rot))
                } else {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx, y: cy + g.rise, size: g.size, ruby: false, role: r, rotationDeg: rot))
                }
                if let ruby = g.ruby, !ruby.isEmpty {
                    let rsize = g.rubySize
                    var ry = cy
                    let rubyScalars = ruby.unicodeScalars.filter { $0 != "|" }
                    for rs in rubyScalars {
                        placeVerticalGlyph(
                            String(rs), x: gx + size * 0.85, y: ry, size: rsize, textProfile: textProfile,
                            fonts: fonts, measurer: measurer, into: &glyphs
                        )
                        ry -= rsize * 1.05
                    }
                }
                if g.kenten {
                    glyphs.append(PlacedGlyph(
                        text: "•", x: columnX - size * 0.42, y: cy - size * 0.15, size: size / 2, ruby: true,
                        role: .jpSerif, rotationDeg: 0
                    ))
                }
                cy -= it.width
            }
        }
        return max(0, lineStart - cy - trailingFill)
    }
}
