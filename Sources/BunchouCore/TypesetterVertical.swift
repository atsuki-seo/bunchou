import Foundation

private enum VerticalEmbeddedPlacer {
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

private func verticalComposeEmbedded(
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
    static func layoutVertical(
        _ ms: Manuscript,
        fonts: FontSetMeasurer?,
        fallback measurer: TextMeasuring,
        options: LayoutOptions
    ) throws -> LayoutResult {
        let numbered = try RefResolver.resolveFigurePaths(try RefResolver.resolve(ms))
        guard let bundle = StyleRegistry.resolvedBundle(for: numbered.setup.style) else {
            let label = numbered.setup.style.trimmingCharacters(in: .whitespaces)
            throw ParseError.message(label.isEmpty ? "style がない" : "未知の style: \(label)")
        }
        let body = bundle.body
        var setup = numbered.setup
        let ms = numbered
        if let v = options.paper { setup.paper = v }
        if let v = options.columns { setup.columns = v }
        if let v = options.marginTopMM { setup.marginTopMM = v }
        if let v = options.marginBottomMM { setup.marginBottomMM = v }
        if let v = options.marginLeftMM { setup.marginLeftMM = v }
        if let v = options.marginRightMM { setup.marginRightMM = v }
        if let v = options.columnGapMM { setup.columnGapMM = v }

        let pageBoxes = PageBoxSetResolve.resolve(bundle: bundle, trimMode: setup.trim)
        let trimIsFinal = PageBoxSetResolve.useTrimAnchorsForPageReferences(trimMode: setup.trim)
        let pageW = pageBoxes.trimWidthPt
        let pageH = pageBoxes.trimHeightPt
        let left = setup.marginLeftMM * mm
        let right = pageW - setup.marginRightMM * mm
        let top = pageH - setup.marginTopMM * mm
        let bottom = setup.marginBottomMM * mm
        let kihon = KihonFrame(left: left, right: right, top: top, bottom: bottom)
        let cols = max(1, setup.columns)
        let gap = setup.columnGapMM * mm
        let columnPitch = setup.lineHeight ?? body.lineHeight
        let lineMeasure = top - bottom
        let fontSize = setup.fontSize ?? body.fontSize
        let ink = fontSize * 1.08
        if ink >= columnPitch {
            throw ParseError.message("字面が行送り以上")
        }
        let defaultHeadingSize = bundle.headingLevel1SizePt ?? (body.fontSize * 1.15)
        let textProfile = setup.textLayoutProfile
        let hyphenOpts: EnglishHyphenator.Options = {
            guard setup.hyphenationEnabled, textProfile != .jlreq else { return .off }
            if ProcessInfo.processInfo.environment["BUNCHOU_HYPHENATION"] == "0" { return .off }
            return EnglishHyphenator.Options(enabled: true)
        }()

        var pages: [PlacedPage] = []
        var glyphs: [PlacedGlyph] = []
        var rules: [PlacedRule] = []
        var fills: [PlacedFill] = []
        var images: [PlacedImage] = []
        var overfullBoxes: [OverfullBox] = []
        let noteReserve: Double = Double(ms.footnotes.count) * 12
        let bottomBandLift = bundle.pageBands.bodyFloorLiftForBottomBandsPt()

        var bodyLayoutStarted = false
        var flushedSheetPageIndex = 0
        var bodyFolioOrdinal = 0
        var sheetFolioOrdinal = 0
        var folioStreamOrdinals: [String: Int] = [:]
        var bodyFlushCount = 0
        var runningMarkLive = ""
        var runningMarkForShipout = ""
        let fixedRunningMark: String? = {
            guard let raw = ms.title.runningTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
            return raw
        }()
        if let fixedRunningMark { runningMarkLive = fixedRunningMark }
        let bandInterpolation = BandLiteralInterpolationContext(title: ms.title)
        let folioRegistry = bundle.pageBands.folioStreamRegistry

        var (flow, colState) = LayoutFlow.vertical(
            kihon: kihon,
            pageW: pageW,
            pageH: pageH,
            cols: cols,
            columnGap: gap,
            lineMeasure: lineMeasure,
            columnPitch: columnPitch,
            startY: top
        )

        var documentEndnoteOrder: [String] = []
        var seenEndnotes: Set<String> = []
        let endnoteByID = Dictionary(uniqueKeysWithValues: ms.endnotes.map { ($0.id, $0) })
        let constants = MathTableLoader.load(fontPath: fonts?.measurer(.math).path ?? FontLocator.defaultSet()?.path(.math) ?? "")

        func colCenterX(_ c: Int) -> Double { flow.colCenterX(c) }
        func colBottomLimit() -> Double { bottom + noteReserve + 8 + bottomBandLift }

        func flushPage() {
            flushedSheetPageIndex += 1
            var isFirstBodyFlush = false
            if folioRegistry.isEmpty {
                sheetFolioOrdinal += 1
                if bodyLayoutStarted {
                    bodyFolioOrdinal += 1
                    isFirstBodyFlush = bodyFlushCount == 0
                    bodyFlushCount += 1
                }
            } else {
                for (streamId, scope) in folioRegistry {
                    let counts = scope == .sheet || (scope == .body && bodyLayoutStarted)
                    if counts { folioStreamOrdinals[streamId, default: 0] += 1 }
                }
                sheetFolioOrdinal = folioStreamOrdinals[FolioScope.sheet.rawValue] ?? sheetFolioOrdinal
                if bodyLayoutStarted {
                    bodyFolioOrdinal = folioStreamOrdinals[FolioScope.body.rawValue] ?? bodyFolioOrdinal
                    isFirstBodyFlush = bodyFlushCount == 0
                    bodyFlushCount += 1
                }
            }
            let bandContext = PageBandFlushContext(
                flushedSheetPageIndex: flushedSheetPageIndex,
                isFirstBodyFlush: isFirstBodyFlush,
                bodyFolioOrdinal: bodyFolioOrdinal,
                sheetFolioOrdinal: sheetFolioOrdinal,
                folioStreamOrdinals: folioStreamOrdinals,
                binding: bundle.pageBands.binding,
                runningMark: runningMarkForShipout
            )
            PageBand.emit(
                geometry: bundle.pageBands,
                frame: kihon,
                pageBoxes: pageBoxes,
                trimIsFinal: trimIsFinal,
                blockProgression: .vertical,
                bandLiterals: ms.bandLiterals,
                interpolation: bandInterpolation,
                context: bandContext,
                measurer: measurer,
                into: &glyphs
            )
            pages.append(PlacedPage(glyphs: glyphs, rules: rules, fills: fills, images: images))
            glyphs = []
            rules = []
            fills = []
            images = []
            runningMarkForShipout = runningMarkLive
        }

        var lineTop = top
        let slotLimit = flow.verticalSlotCount()

        func newColumn() {
            colState.col += 1
            if colState.col >= slotLimit {
                flushPage()
                colState.col = 0
                lineTop = top
            }
            colState.inlineY = lineTop
        }

        func ensureVertical(_ need: Double) {
            if colState.inlineY - need < colBottomLimit() { newColumn() }
        }

        func currentInlineMeasure() -> Double {
            max(columnPitch, lineTop - colBottomLimit())
        }

        func remainingEmbedWidth() -> Double {
            let anchorRight = min(kihon.right, colCenterX(colState.col) + columnPitch * 0.55)
            return max(0, anchorRight - kihon.left)
        }

        func startFreshVerticalPage() {
            flushPage()
            colState.col = 0
            lineTop = top
            colState.inlineY = top
        }

        func fitEmbedded(width: Double, height: Double) {
            let needH = height + 16
            let pageHasInk = colState.col > 0 || abs(colState.inlineY - lineTop) > 0.5
            if width > remainingEmbedWidth() + 0.5, pageHasInk {
                startFreshVerticalPage()
            }
            ensureVertical(needH)
            if width > remainingEmbedWidth() + 0.5, colState.col > 0 {
                startFreshVerticalPage()
                ensureVertical(needH)
            }
        }

        func emitEmbedded(_ blocks: [Block]) throws {
            let frag = try verticalComposeEmbedded(
                blocks, lineMeasure: right - left, manuscript: ms, fonts: fonts, measurer: measurer, options: options, eqNo: &eqNo
            )
            fitEmbedded(width: frag.width, height: frag.height)
            let placed = VerticalEmbeddedPlacer.place(
                frag, kihon: kihon, columnPitch: columnPitch, col: colState.col,
                inlineY: colState.inlineY, colCenterX: colCenterX
            )
            let chunk = VerticalEmbeddedPlacer.apply(
                placed, flow: &flow, colState: &colState, cols: slotLimit, top: lineTop, bottomLimit: colBottomLimit()
            )
            glyphs.append(contentsOf: chunk.glyphs)
            rules.append(contentsOf: chunk.rules)
            fills.append(contentsOf: chunk.fills)
            images.append(contentsOf: chunk.images)
            if chunk.flushPage {
                flushPage()
                lineTop = top
                colState.inlineY = top
            }
        }

        func registerEndnoteMark(_ id: String) {
            if seenEndnotes.insert(id).inserted { documentEndnoteOrder.append(id) }
        }

        func placeEndnotesVertical(_ ids: [String]) {
            guard !ids.isEmpty else { return }
            let size = body.referenceSize
            colState.inlineY -= columnPitch * 0.25
            for id in ids {
                guard let note = endnoteByID[id] else { continue }
                let prefix = ms.notesPolicy.endnote.markDisplay(id: id) + "　"
                let inlines: [Inline] = [.text(prefix)] + note.inlines
                let items = buildItems(
                    inlines, size: size, measurer: measurer, fonts: fonts, constants: constants,
                    indent: false, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts
                )
                var remaining = items
                while !remaining.isEmpty {
                    let measure = currentInlineMeasure()
                    let solved = Breaker.solve(remaining, lineWidth: measure)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(remaining.count - 1, 0), ratio: 0, demerits: 0)]
                    guard let br = breaks.first else { break }
                    ensureVertical(columnPitch)
                    _ = placeLineVertical(
                        remaining, br, columnX: colCenterX(colState.col), yTop: colState.inlineY, lineMeasure: measure,
                        size: size, align: .left, textProfile: textProfile, fonts: fonts, measurer: measurer,
                        into: &glyphs, rules: &rules, fills: &fills
                    )
                    colState.inlineY -= columnPitch
                    let next = min(br.end + 1, remaining.count)
                    remaining = Array(remaining[next...])
                }
            }
        }

        var bodyTop = top
        if !bundle.frontMatterSteps.isEmpty {
            bodyTop = FrontMatterPlacer.place(
                steps: bundle.frontMatterSteps,
                title: ms.title,
                y: top,
                left: left,
                right: right,
                options: options,
                body: body,
                measurer: measurer,
                into: &glyphs
            )
        }
        colState.inlineY = bodyTop
        lineTop = bodyTop

        var secNo = 0
        var subNo = 0
        var appNo = 0
        var eqNo = 0
        var inAppendix = false

        for block in ms.blocks {
            if !bodyLayoutStarted { bodyLayoutStarted = true }
            switch block {
            case .heading(let level, let text, _, let hFontPt):
                let size = level == 1 ? (hFontPt ?? setup.headingFontSizePt ?? defaultHeadingSize) : fontSize
                let need = Double(text.count) * columnPitch + columnPitch
                ensureVertical(need)
                var cy = colState.inlineY
                let label = bundle.headingRules.format(text, level: level, inAppendix: inAppendix, section: &secNo, subsection: &subNo, appendix: &appNo)
                for ch in label {
                    cy -= columnPitch
                    placeVerticalGlyph(
                        String(ch), x: colCenterX(colState.col), y: cy, size: size, textProfile: textProfile,
                        fonts: fonts, measurer: measurer, role: .jpSans, into: &glyphs
                    )
                }
                colState.inlineY = cy - columnPitch * 0.5
                if level == 1, fixedRunningMark == nil { runningMarkLive = label }
            case .paragraph(let inlines, let align):
                var paraEndnotes: [String] = []
                for inline in inlines {
                    if case .endnoteMark(let id) = inline {
                        registerEndnoteMark(id)
                        paraEndnotes.append(id)
                    }
                }
                let items = buildItems(
                    inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants,
                    indent: true, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts
                )
                var remaining = items
                while !remaining.isEmpty {
                    let measure = currentInlineMeasure()
                    let solved = Breaker.solve(remaining, lineWidth: measure)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: remaining.count - 1, ratio: 0, demerits: 0)]
                    guard let br = breaks.first else { break }
                    var need = columnPitch
                    let end = min(br.end, remaining.count - 1)
                    var natural = 0.0
                    if br.start <= end {
                        for i in br.start...end {
                            natural += remaining[i].width
                            need = max(need, remaining[i].width + remaining[i].height + remaining[i].depth)
                        }
                    }
                    if natural > measure + listingOverfullSlopPt {
                        overfullBoxes.append(OverfullBox(
                            pageIndex: pages.count,
                            x: colCenterX(colState.col),
                            y: colState.inlineY,
                            width: natural,
                            measureMax: measure,
                            kind: "paragraph"
                        ))
                    }
                    var previewGlyphs: [PlacedGlyph] = []
                    var previewRules: [PlacedRule] = []
                    var previewFills: [PlacedFill] = []
                    let previewConsumed = placeLineVertical(
                        remaining, br, columnX: colCenterX(colState.col), yTop: colState.inlineY, lineMeasure: measure,
                        size: fontSize, align: align, textProfile: textProfile, fonts: fonts, measurer: measurer,
                        into: &previewGlyphs, rules: &previewRules, fills: &previewFills
                    )
                    ensureVertical(max(previewConsumed, columnPitch))
                    let placedMeasure = currentInlineMeasure()
                    let consumed = placeLineVertical(
                        remaining, br, columnX: colCenterX(colState.col), yTop: colState.inlineY, lineMeasure: placedMeasure,
                        size: fontSize, align: align, textProfile: textProfile, fonts: fonts, measurer: measurer,
                        into: &glyphs, rules: &rules, fills: &fills
                    )
                    colState.inlineY -= max(consumed, columnPitch)
                    let next = min(br.end + 1, remaining.count)
                    remaining = Array(remaining[next...])
                }
                colState.inlineY -= columnPitch * 0.15
                if ms.notesPolicy.endnote.placement == .paragraph, !paraEndnotes.isEmpty {
                    var seen = Set<String>()
                    let ordered = paraEndnotes.filter { seen.insert($0).inserted }
                    placeEndnotesVertical(ordered)
                }
            case .columnBreak:
                newColumn()
            case .displayMath(let dm):
                try emitEmbedded([.displayMath(dm)])
            case .table(let table):
                try emitEmbedded([.table(table)])
            case .figure(let fig):
                try emitEmbedded([.figure(fig)])
            case .list(let list):
                try emitEmbedded([.list(list)])
            case .references(let refs):
                try emitEmbedded([.references(refs)])
            case .theorem(let kind, let bodyInlines, let label):
                try emitEmbedded([.theorem(kind: kind, body: bodyInlines, label: label)])
            case .listing(let listing):
                try emitEmbedded([.listing(listing)])
            case .algorithm(let alg):
                try emitEmbedded([.algorithm(alg)])
            case .acknowledgment(let paras):
                try emitEmbedded([.acknowledgment(paras)])
            case .appendix:
                inAppendix = true
                appNo = 0
                try emitEmbedded([.appendix])
            }
        }

        if ms.notesPolicy.endnote.placement == .document, !documentEndnoteOrder.isEmpty {
            placeEndnotesVertical(documentEndnoteOrder)
        }

        if !ms.footnotes.isEmpty {
            func paintFootnotes(into target: inout [PlacedGlyph]) {
                var ny = bottom + 8
                for fn in ms.footnotes.reversed() {
                    let text = inlinesPlain(fn.inlines)
                    place("\(fn.id) \(text)", x: left, y: ny, size: options.noteSize, measurer: measurer, into: &target)
                    ny += 12
                }
            }
            if glyphs.isEmpty, rules.isEmpty, fills.isEmpty, images.isEmpty, !pages.isEmpty {
                var last = pages.removeLast()
                paintFootnotes(into: &last.glyphs)
                pages.append(last)
            } else {
                paintFootnotes(into: &glyphs)
            }
        }

        if !glyphs.isEmpty || !rules.isEmpty || !fills.isEmpty || !images.isEmpty {
            flushPage()
        }
        if pages.isEmpty {
            pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: []))
        }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: .vertical,
            overfullBoxes: overfullBoxes,
            pageBoxes: pageBoxes
        )
    }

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
                paintMath(g.math!, x: columnX - g.math!.width / 2, y: cy - g.math!.height, into: &glyphs, rules: &rules, fills: &fills)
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
