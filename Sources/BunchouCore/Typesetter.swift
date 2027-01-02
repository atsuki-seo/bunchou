import Foundation

public enum Typesetter {
    public static let mm = 72.0 / 25.4
    static let listingOverfullSlopPt = 0.5

    public static func layout(_ ms: Manuscript, measurer: TextMeasuring, options: LayoutOptions = LayoutOptions()) throws -> LayoutResult {
        if let fonts = measurer as? FontSetMeasurer {
            return try layout(ms, fonts: fonts, options: options)
        }
        if let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) {
            return try layout(ms, fonts: fonts, options: options)
        }
        return try layout(ms, fonts: nil, fallback: measurer, options: options)
    }

    public static func layout(
        _ ms: Manuscript,
        fonts: FontSetMeasurer,
        options: LayoutOptions = LayoutOptions(),
        styles: StyleCatalog? = nil
    ) throws -> LayoutResult {
        try layout(ms, fonts: fonts, fallback: fonts, options: options, styles: styles)
    }

    static func layout(
        _ ms: Manuscript,
        fonts: FontSetMeasurer?,
        fallback measurer: TextMeasuring,
        options: LayoutOptions,
        styles: StyleCatalog? = nil
    ) throws -> LayoutResult {
        let styles = try styles ?? StyleRegistry.loadedCatalog()
        let logHyphenSource = ms.setup.blockProgression != .vertical
        let prepared = try LayoutPrepare.make(ms, fonts: fonts, options: options, styles: styles, logHyphenSource: logHyphenSource)
        let ms = prepared.manuscript
        let bundle = prepared.bundle
        let body = bundle.body
        let setup = prepared.setup
        let pageBoxes = prepared.pageBoxes
        let trimIsFinal = prepared.trimIsFinal
        let pageW = prepared.pageW
        let pageH = prepared.pageH
        let left = prepared.left
        let right = prepared.right
        let top = prepared.top
        let bottom = prepared.bottom
        let cols = prepared.cols
        let gap = prepared.gap
        let colW = prepared.colW
        let fontSize = prepared.fontSize
        let lineH = prepared.lineH
        let defaultHeadingSize = prepared.defaultHeadingSize
        let textProfile = prepared.textProfile
        let hyphenOpts = prepared.hyphenOpts
        let vertical = setup.blockProgression == .vertical
        let columnPitch = lineH
        let lineMeasure = vertical ? (top - bottom) : colW

        var pages: [PlacedPage] = []
        var glyphs: [PlacedGlyph] = []
        var rules: [PlacedRule] = []
        var fills: [PlacedFill] = []
        var images: [PlacedImage] = []
        let kihon = prepared.kihon
        var flow: LayoutFlow
        var colState: LayoutFlow.ColumnState
        if vertical {
            (flow, colState) = LayoutFlow.vertical(
                kihon: kihon,
                pageW: pageW,
                pageH: pageH,
                cols: cols,
                columnGap: gap,
                lineMeasure: lineMeasure,
                columnPitch: columnPitch,
                startY: top
            )
        } else {
            (flow, colState) = LayoutFlow.horizontal(
                kihon: kihon,
                pageW: pageW,
                pageH: pageH,
                cols: cols,
                columnGap: gap,
                colW: colW,
                lineH: lineH,
                startY: top
            )
        }
        var lineTop = top
        let slotLimit = vertical ? flow.verticalSlotCount() : cols
        var bodyLayoutStarted = false
        var documentEndnoteOrder: [String] = []
        var seenEndnotes: Set<String> = []
        let endnoteByID = Dictionary(uniqueKeysWithValues: ms.endnotes.map { ($0.id, $0) })
        var overfullBoxes: [OverfullBox] = []
        var shipout = PageShipout(runningTitle: ms.title.runningTitle)
        let fixedRunningMark: String? = {
            guard let raw = ms.title.runningTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
            return raw
        }()
        let bandInterpolation = BandLiteralInterpolationContext(title: ms.title)
        let folioRegistry = bundle.pageBands.folioStreamRegistry

        func flushPage() {
            shipout.flush(
                pages: &pages,
                glyphs: &glyphs,
                rules: &rules,
                fills: &fills,
                images: &images,
                bodyLayoutStarted: bodyLayoutStarted,
                folioRegistry: folioRegistry,
                binding: bundle.pageBands.binding,
                geometry: bundle.pageBands,
                frame: kihon,
                pageBoxes: pageBoxes,
                trimIsFinal: trimIsFinal,
                blockProgression: setup.blockProgression,
                bandLiterals: ms.bandLiterals,
                interpolation: bandInterpolation,
                measurer: measurer
            )
            spanFloor = nil
        }

        func registerEndnoteMark(_ id: String) {
            if seenEndnotes.insert(id).inserted {
                documentEndnoteOrder.append(id)
            }
        }

        func placeEndnotes(_ ids: [String]) {
            guard !ids.isEmpty else { return }
            let size = body.referenceSize
            colState.inlineY -= 4
            for id in ids {
                guard let note = endnoteByID[id] else { continue }
                let prefix = ms.notesPolicy.endnote.markDisplay(id: id) + "　"
                let prefixW = width(of: prefix, size: size, measurer: measurer)
                let items = buildItems(note.inlines, size: size, measurer: measurer, fonts: fonts, constants: constants, indent: false, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts)
                let solved = Breaker.solve(items, lineWidth: colW - prefixW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                for (bi, br) in breaks.enumerated() {
                    ensure(lineH)
                    colState.inlineY -= lineH
                    if bi == 0 {
                        place(prefix, x: flow.colLeft(colState.col), y: colState.inlineY, size: size, measurer: measurer, into: &glyphs)
                    }
                    placeLine(items, br, x: flow.colLeft(colState.col) + prefixW, y: colState.inlineY, width: colW - prefixW, size: size, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                }
            }
            colState.inlineY -= 4
        }

        var y = top
        let constants = prepared.constants
        if !bundle.frontMatterSteps.isEmpty {
            y = FrontMatterPlacer.place(
                steps: bundle.frontMatterSteps,
                title: ms.title,
                y: y,
                left: left,
                right: right,
                options: options,
                body: body,
                measurer: measurer,
                into: &glyphs
            )
        }

        let bodyTop = y
        colState.inlineY = bodyTop
        lineTop = bodyTop
        var spanFloor: Double? = nil
        let noteReserve = prepared.noteReserve
        let bottomBandLift = prepared.bottomBandLift

        var bottomFloatLift = 0.0
        func colBottom() -> Double { bottom + noteReserve + 8 + bottomBandLift + bottomFloatLift }

        func columnTop() -> Double {
            if let floor = spanFloor { return floor }
            return pages.isEmpty && ms.title.title != nil ? bodyTop : top
        }

        var leftColumnEndY: Double? = nil

        var holding: [HeldFloat] = []
        var placingFloat = false

        func colCenterX(_ c: Int) -> Double { flow.colCenterX(c) }
        func colBottomLimit() -> Double { bottom + noteReserve + 8 + bottomBandLift }

        func newColumn() {
            if !vertical {
                drainBottomFloats()
                if colState.col == 0 { leftColumnEndY = colState.inlineY }
            }
            let advance = Fragmentation.nextColumn(current: colState.col, limit: slotLimit)
            colState.col = advance.column
            if advance.startedNewPage {
                flushPage()
                if vertical {
                    lineTop = top
                    colState.inlineY = lineTop
                } else {
                    colState.inlineY = top
                    leftColumnEndY = nil
                }
            } else if vertical {
                colState.inlineY = lineTop
            } else {
                colState.inlineY = columnTop()
            }
            if !vertical {
                bottomFloatLift = 0
                drainTopFloats()
            }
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
            ensure(needH)
            if width > remainingEmbedWidth() + 0.5, colState.col > 0 {
                startFreshVerticalPage()
                ensure(needH)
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
                    ensure(columnPitch)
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

        func occupiedFloor() -> Double {
            if colState.col > 0, let leftEnd = leftColumnEndY {
                return min(colState.inlineY, leftEnd)
            }
            return colState.inlineY
        }

        func startNextPage() {
            drainBottomFloats()
            flushPage()
            colState.col = 0
            colState.inlineY = top
            leftColumnEndY = nil
            bottomFloatLift = 0
            drainTopFloats()
        }

        func ensure(_ h: Double) {
            let limit = vertical ? colBottomLimit() : colBottom()
            if Fragmentation.mustAdvance(cursor: colState.inlineY, need: h, limit: limit) { newColumn() }
        }

        func envPositiveInt(_ key: String, default fallback: Int) -> Int {
            if let raw = ProcessInfo.processInfo.environment[key], let value = Int(raw), value >= 1 {
                return value
            }
            return fallback
        }

        let westernPagination = textProfile != .jlreq
        let widowLines = envPositiveInt("BUNCHOU_WIDOWS", default: westernPagination ? 2 : 1)
        let orphanLines = envPositiveInt("BUNCHOU_ORPHANS", default: westernPagination ? 2 : 1)

        func remainingLineSlots() -> Int {
            let limit = vertical ? colBottomLimit() : colBottom()
            let avail = colState.inlineY - limit
            if avail <= 0 { return 0 }
            return max(0, Int((avail / lineH).rounded(.down)))
        }

        func gridOrigin() -> Double { columnTop() }

        func snapGrid() {
            guard cols > 1 else { return }
            let origin = gridOrigin()
            let used = origin - colState.inlineY
            if used <= 0.01 { return }
            let steps = ((used - 0.01) / lineH).rounded(.up)
            colState.inlineY = origin - steps * lineH
        }

        func leaveOccupiedBaseline() {
            if abs(colState.inlineY - columnTop()) > 0.5 {
                colState.inlineY -= max(fontSize, 10)
            }
        }

        func takeGrid(_ need: Double) {
            snapGrid()
            let slots = max(1, Int(((need - 0.01) / lineH).rounded(.up)))
            ensure(Double(slots) * lineH)
            snapGrid()
            colState.inlineY -= Double(slots) * lineH
        }

        var figNo = 0
        var tblNo = 0
        var eqNo = 0
        var algNo = 0
        var thmNo = 0
        var secNo = 0
        var subNo = 0
        var appNo = 0
        var inAppendix = false
        var sectionThm = 0
        var sectionLem = 0
        var sectionDef = 0

        func placeCaption(_ caption: Caption, prefix: String, y: inout Double, pinnedColumn: Int? = nil) {
            let size = body.captionSize
            if !caption.japanese.isEmpty || !prefix.isEmpty {
                if y - lineH < colBottom() {
                    if pinnedColumn == nil { newColumn(); y = colState.inlineY } else { y = colBottom() + lineH }
                }
                let column = pinnedColumn ?? colState.col
                y -= lineH
                place(prefix, x: flow.colLeft(column), y: y, size: size, measurer: measurer, role: .jpSans, into: &glyphs)
                let items = buildItems(caption.japanese, size: size, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                placeLine(items, br, x: flow.colLeft(column) + width(of: prefix, size: size, measurer: measurer), y: y, width: colW, size: size, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
            }
            if !caption.english.isEmpty {
                if y - lineH < colBottom() {
                    if pinnedColumn == nil { newColumn(); y = colState.inlineY } else { y = colBottom() + lineH }
                }
                let column = pinnedColumn ?? colState.col
                y -= cols > 1 ? lineH : lineH * 0.9
                let enPrefix = prefix.replacingOccurrences(of: "図", with: "Fig. ").replacingOccurrences(of: "表", with: "Table ")
                place(enPrefix, x: flow.colLeft(column), y: y, size: size * 0.95, measurer: measurer, role: .latinItalic, into: &glyphs)
                let items = buildItems(caption.english, size: size * 0.95, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                placeLine(items, br, x: flow.colLeft(column) + width(of: enPrefix, size: size * 0.95, measurer: measurer), y: y, width: colW, size: size * 0.95, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
            }
        }

        func measureFigureBox(_ fig: FigureBlock) throws -> LayoutBox {
            let textW = right - left
            if let picture = fig.pictureSource,
               !picture.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let pic = try PictureParse.parsePictureSource(picture)
                let program = PictureLower.lower(pic)
                let math = PicturePaint.mathBox(from: program)
                return FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: textW)
            }
            if let uml = fig.umlSource, !uml.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let math = try DiagramPaint.mathBox(uml: uml)
                return FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: textW)
            }
            if let mermaid = fig.mermaidSource, !mermaid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let math = try DiagramPaint.mathBox(mermaid: mermaid)
                return FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: textW)
            }
            if let diagram = fig.diagramSource, !diagram.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let fonts {
                let figPol = ms.notesPolicy.figure
                let env = figPol.diagramEnvironment
                let wrapped = "\\begin{\(env)}\n\(diagram)\n\\end{\(env)}"
                let src = diagram.contains("\\begin{\(env)}") ? diagram : (figPol.wrapBareSource ? wrapped : diagram)
                let math = MathLayout.box(src, style: .display, size: fontSize, fonts: fonts, constants: constants)
                return FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: textW)
            }
            return try FigureMeasure.rasterBox(figure: fig, columnWidth: colW, textWidth: textW)
        }

        func paintHeldFloat(_ item: HeldFloat, restoreY: Bool) {
            let savedY = colState.inlineY
            let savedCol = colState.col
            let span = item.span && cols > 1
            let bandW = span ? (right - left) : colW
            let x0 = span ? left : flow.colLeft(colState.col)
            if span {
                colState.col = 0
                leftColumnEndY = nil
            }
            let captionSide: CaptionSide = item.kind == .figure ? bundle.floats.figureCaption : bundle.floats.tableCaption
            if captionSide == .above {
                var capY = colState.inlineY
                placeCaption(item.caption, prefix: item.prefix, y: &capY, pinnedColumn: span ? 0 : colState.col)
                colState.inlineY = capY - 4
            }
            switch item.box.content {
            case .raster(let path):
                colState.inlineY -= item.box.height
                let figX = x0 + max(0, (bandW - item.box.width) / 2)
                images.append(PlacedImage(path: path, x: figX, y: colState.inlineY, width: item.box.width, height: item.box.height, pdf: ImageMetrics.isPDF(path)))
            case .drawing(let math, let scale):
                colState.inlineY -= item.box.height
                let fx = x0 + max(0, (bandW - item.box.width) / 2)
                paintMath(math, x: fx, y: colState.inlineY, scale: scale, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                colState.inlineY -= item.box.depth
            case .table(let geometry):
                if let table = item.table {
                    TableLayout.place(
                        table: table, geometry: geometry, x: x0, yTop: &colState.inlineY, lineH: lineH, measurer: measurer,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        rows: 0..<geometry.rowPlans.count, repeatHeaderFrom: nil, headerRows: 0
                    )
                }
            }
            if captionSide == .below {
                var capY = colState.inlineY
                placeCaption(item.caption, prefix: item.prefix, y: &capY, pinnedColumn: span ? 0 : colState.col)
                colState.inlineY = capY
            }
            colState.inlineY -= 8
            if span {
                spanFloor = colState.inlineY
                colState.col = 0
            } else if restoreY {
                colState.inlineY = savedY
                colState.col = savedCol
            } else {
                snapGrid()
            }
        }

        func atColumnTop() -> Bool {
            abs(colState.inlineY - columnTop()) < 1.5
        }

        func canPlaceTop(_ item: HeldFloat) -> Bool {
            if item.span && cols > 1 {
                let pageTop = pages.isEmpty && ms.title.title != nil ? bodyTop : top
                return colState.col == 0 && leftColumnEndY == nil && colState.inlineY >= pageTop - 1.5 && (colState.inlineY - colBottom()) >= item.totalHeight
            }
            return item.areas.top && (colState.inlineY - colBottom()) >= item.totalHeight
        }

        func canPlaceBottom(_ item: HeldFloat) -> Bool {
            !item.span && item.areas.bottom && (colState.inlineY - colBottom()) >= item.totalHeight
        }

        func drainTopFloats() {
            guard !placingFloat else { return }
            placingFloat = true
            defer { placingFloat = false }
            var progressed = true
            while progressed {
                progressed = false
                for kind in [FloatKind.figure, FloatKind.table] {
                    if let idx = FloatQueue.firstPlaceableIndex(in: holding, kind: kind, where: { canPlaceTop($0) }) {
                        let item = holding.remove(at: idx)
                        paintHeldFloat(item, restoreY: false)
                        progressed = true
                        break
                    }
                }
            }
        }

        func drainBottomFloats() {
            guard !placingFloat else { return }
            placingFloat = true
            defer { placingFloat = false }
            var batch: [HeldFloat] = []
            var progressed = true
            while progressed {
                progressed = false
                for kind in [FloatKind.figure, FloatKind.table] {
                    if let idx = FloatQueue.firstPlaceableIndex(in: holding, kind: kind, where: { candidate in
                        guard canPlaceBottom(candidate) else { return false }
                        let used = batch.reduce(0.0) { $0 + $1.totalHeight }
                        return (colState.inlineY - colBottom() - used) >= candidate.totalHeight
                    }) {
                        batch.append(holding.remove(at: idx))
                        progressed = true
                        break
                    }
                }
            }
            guard !batch.isEmpty else { return }
            let saved = colState.inlineY
            let floor = colBottom()
            let stackH = batch.reduce(0.0) { $0 + $1.totalHeight }
            var cursor = floor + stackH
            for item in batch {
                colState.inlineY = cursor
                paintHeldFloat(item, restoreY: true)
                cursor -= item.totalHeight
            }
            bottomFloatLift += stackH
            colState.inlineY = saved
        }

        func offerFloat(_ item: HeldFloat) {
            let blocked = holding.contains { $0.kind == item.kind }
            if !blocked, canPlaceTop(item), atColumnTop() || item.span {
                paintHeldFloat(item, restoreY: false)
                return
            }
            if !blocked, !item.span, item.areas.here, (colState.inlineY - colBottom()) >= item.totalHeight {
                paintHeldFloat(item, restoreY: false)
                return
            }
            holding.append(item)
        }

        func flushHoldingFloats() {
            var guardCount = 0
            while !holding.isEmpty, guardCount < 32 {
                guardCount += 1
                let before = holding.count
                drainBottomFloats()
                if holding.isEmpty { break }
                if holding.contains(where: { $0.span && cols > 1 }) {
                    startNextPage()
                } else {
                    newColumn()
                }
                drainTopFloats()
                if holding.count == before, !holding.isEmpty {
                    let item = holding.removeFirst()
                    if item.span && cols > 1 {
                        startNextPage()
                    } else if (colState.inlineY - colBottom()) < item.totalHeight {
                        newColumn()
                    }
                    paintHeldFloat(item, restoreY: false)
                }
            }
        }

        if !vertical { drainTopFloats() }

        var previousWasHeading = false
        for block in ms.blocks {
            if !bodyLayoutStarted {
                bodyLayoutStarted = true
            }
            if !vertical { snapGrid() }
            let indentParagraph = !previousWasHeading
            previousWasHeading = false
            switch block {
            case .heading(let level, let text, let hAlign, let hFontPt):
                previousWasHeading = true
                if vertical {
                    let size = level == 1 ? (hFontPt ?? setup.headingFontSizePt ?? defaultHeadingSize) : fontSize
                    let need = Double(text.count) * columnPitch + columnPitch
                    ensure(need)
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
                    if level == 1, fixedRunningMark == nil { shipout.runningMarkLive = label }
                } else {
                    let size = level == 1 ? (hFontPt ?? setup.headingFontSizePt ?? defaultHeadingSize) : body.fontSize
                    let need = headingVerticalReserve(headingSize: size, lineH: lineH)
                    if colState.inlineY - need < colBottom() + lineH { newColumn() }
                    takeGrid(need)
                    let label = bundle.headingRules.format(text, level: level, inAppendix: inAppendix, section: &secNo, subsection: &subNo, appendix: &appNo)
                    if bundle.theoremRules.perSection, level == 1, !inAppendix {
                        sectionThm = 0; sectionLem = 0; sectionDef = 0
                    }
                    let labelW = width(of: label, size: size, measurer: measurer)
                    var hx = flow.colLeft(colState.col)
                    switch hAlign {
                    case .center: hx = flow.colLeft(colState.col) + max(0, (colW - labelW) / 2)
                    case .right: hx = flow.colLeft(colState.col) + colW - labelW
                    default: break
                    }
                place(label, x: hx, y: colState.inlineY, size: size, measurer: measurer, role: .jpSans, into: &glyphs)
                if level == 1, fixedRunningMark == nil {
                    shipout.runningMarkLive = label
                }
                }
            case .paragraph(let inlines, let align):
                if vertical {
                    var paraEndnotes: [String] = []
                    for inline in inlines {
                        if case .endnoteMark(let id) = inline {
                            registerEndnoteMark(id)
                            paraEndnotes.append(id)
                        }
                    }
                    let items = buildItems(
                        inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants,
                        indent: indentParagraph, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts,
                        vertical: true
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
                        ensure(max(previewConsumed, columnPitch))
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
                } else {
                        var paraEndnotes: [String] = []
                        for inline in inlines {
                            if case .endnoteMark(let id) = inline {
                                registerEndnoteMark(id)
                                paraEndnotes.append(id)
                            }
                        }
                        let items = buildItems(inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: indentParagraph, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts, vertical: vertical)
                        let solved = Breaker.solve(items, lineWidth: colW)
                        let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                        var breakIndex = 0
                        var placedInFragment = 0
                        while breakIndex < breaks.count {
                            if widowLines > 1 || orphanLines > 1 {
                                var slots = remainingLineSlots()
                                if slots <= 0 {
                                    newColumn()
                                    placedInFragment = 0
                                    slots = remainingLineSlots()
                                }
                                let linesLeft = breaks.count - breakIndex
                                if placedInFragment == 0, slots < orphanLines, linesLeft > slots {
                                    newColumn()
                                    placedInFragment = 0
                                    continue
                                }
                                var take = min(max(slots, 1), linesLeft)
                                let leftover = linesLeft - take
                                if leftover > 0, leftover < widowLines {
                                    take = linesLeft - widowLines
                                    if take < orphanLines {
                                        newColumn()
                                        placedInFragment = 0
                                        continue
                                    }
                                }
                                if take <= 0 {
                                    newColumn()
                                    placedInFragment = 0
                                    continue
                                }
                                for _ in 0..<take {
                                    let br = breaks[breakIndex]
                                    var need = lineH
                                    let end = min(br.end, items.count - 1)
                                    if br.start <= end {
                                        for i in br.start...end {
                                            need = max(need, items[i].height + items[i].depth + 4)
                                        }
                                    }
                                    if cols > 1 {
                                        takeGrid(need)
                                    } else {
                                        ensure(need)
                                        colState.inlineY -= need
                                    }
                                    placeLine(items, br, x: flow.colLeft(colState.col), y: colState.inlineY, width: colW, size: fontSize, align: align, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                                    breakIndex += 1
                                    placedInFragment += 1
                                }
                                if breakIndex < breaks.count {
                                    newColumn()
                                    placedInFragment = 0
                                }
                            } else {
                                let br = breaks[breakIndex]
                                var need = lineH
                                let end = min(br.end, items.count - 1)
                                if br.start <= end {
                                    for i in br.start...end {
                                        need = max(need, items[i].height + items[i].depth + 4)
                                    }
                                }
                                if cols > 1 {
                                    takeGrid(need)
                                } else {
                                    ensure(need)
                                    colState.inlineY -= need
                                }
                                placeLine(items, br, x: flow.colLeft(colState.col), y: colState.inlineY, width: colW, size: fontSize, align: align, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                                breakIndex += 1
                            }
                        }
                        if cols <= 1 { colState.inlineY -= 2 }
                        if ms.notesPolicy.endnote.placement == .paragraph, !paraEndnotes.isEmpty {
                            var seen = Set<String>()
                            let ordered = paraEndnotes.filter { seen.insert($0).inserted }
                            placeEndnotes(ordered)
                        }
                }
            case .columnBreak:
                newColumn()
            case .figure(let fig):
                if vertical {
                    try emitEmbedded([.figure(fig)])
                } else {
                    figNo += 1
                    leaveOccupiedBaseline()
                    let box = try measureFigureBox(fig)
                    let prefix = "図\(figNo)　"
                    let capH = FigureMeasure.captionHeight(caption: fig.caption, prefix: prefix, lineH: lineH, columns: cols)
                    let span = fig.span && cols > 1
                    let areas = bundle.floats.allowedAreas(kind: .figure, span: span, manuscript: fig.placement)
                    offerFloat(HeldFloat(
                        kind: .figure,
                        number: figNo,
                        span: span,
                        areas: areas,
                        box: box,
                        caption: fig.caption,
                        captionHeight: capH,
                        callOutPage: pages.count,
                        callOutColumn: colState.col,
                        figure: fig,
                        table: nil
                    ))
                }
            case .displayMath(let dm):
                if vertical {
                    try emitEmbedded([.displayMath(dm)])
                } else {
                    eqNo += 1
                    let box: MathBox
                    if let fonts {
                        box = MathLayout.box(dm.source, style: .display, size: fontSize, fonts: fonts, constants: constants)
                } else {
                        box = MathBox(width: 0, height: fontSize, depth: 0, italic: 0, draws: [], fills: [])
                    }
                    let need = max(lineH * 1.6, box.height + box.depth + 10)
                    ensure(need)
                    colState.inlineY -= box.height + 6
                    let indent: Double = {
                        switch bundle.displayMathRules.placement {
                        case .indentOneEm: return fontSize
                        case .center: return max(0, (colW - box.width) / 2)
                        }
                    }()
                    let x = flow.colLeft(colState.col) + indent
                    paintMath(box, x: x, y: colState.inlineY, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                    if dm.label != nil || true {
                        let num = "(\(eqNo))"
                        place(num, x: flow.colLeft(colState.col) + colW - width(of: num, size: fontSize, measurer: measurer), y: colState.inlineY, size: fontSize, measurer: measurer, role: .latinRoman, into: &glyphs)
                    }
                    colState.inlineY -= box.depth + 8
                    snapGrid()
                }
            case .list(let list):
                if vertical {
                    try emitEmbedded([.list(list)])
                } else {
                    let listCursor = ListBaselineCursor(colState.inlineY)
                    ListLayout.paint(
                        list, left: flow.colLeft(colState.col), colW: colW, cursor: listCursor, advanceLine: {
                            if cols > 1 { takeGrid(lineH); listCursor.y = colState.inlineY }
                            else { ensure(lineH); listCursor.y -= lineH; colState.inlineY = listCursor.y }
                        },
                        fontSize: fontSize, lineH: lineH, textProfile: textProfile, language: setup.language,
                        hyphen: hyphenOpts, fonts: fonts, constants: constants, measurer: measurer,
                        glyphs: &glyphs, rules: &rules, fills: &fills
                    )
                    colState.inlineY = listCursor.y - 4
                    snapGrid()
                }
            case .references(let refs):
                if vertical {
                    try emitEmbedded([.references(refs)])
                } else {
                    ensure(lineH * 2)
                    colState.inlineY -= lineH
                    place("参考文献", x: flow.colLeft(colState.col), y: colState.inlineY, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                    colState.inlineY -= 4
                    for (idx, ref) in refs.enumerated() {
                        let label = bundle.referenceListRules.prefix(for: idx + 1)
                        let items = buildItems(ref, size: body.referenceSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                        let solved = Breaker.solve(items, lineWidth: colW - fontSize * 2)
                        let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                        for (bi, br) in breaks.enumerated() {
                            if cols > 1 { takeGrid(lineH) } else { ensure(lineH); colState.inlineY -= lineH }
                            if bi == 0 {
                                place(label, x: flow.colLeft(colState.col), y: colState.inlineY, size: body.referenceSize, measurer: measurer, into: &glyphs)
                            }
                            placeLine(items, br, x: flow.colLeft(colState.col) + fontSize * 2, y: colState.inlineY, width: colW - fontSize * 2, size: body.referenceSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                        }
                    }
                    colState.inlineY -= 6
                }
            case .table(let table):
                if vertical {
                    try emitEmbedded([.table(table)])
                } else {
                    tblNo += 1
                    leaveOccupiedBaseline()
                    let span = table.span && cols > 1
                    let spanW = span ? (right - left) : colW
                    let tableGeo = TableLayout.prepareGeometry(table: table, width: spanW, lineH: lineH, fontSize: fontSize, padEm: bundle.tableCellPadEm, measurer: measurer, fonts: fonts, constants: constants)
                    let box = FigureMeasure.tableBox(table: table, geometry: tableGeo, span: span)
                    let prefix = "表\(tblNo)　"
                    let capH = FigureMeasure.captionHeight(caption: table.caption, prefix: prefix, lineH: lineH, columns: cols)
                    let columnH = columnTop() - (bottom + noteReserve + 8 + bottomBandLift)
                    if box.totalHeight + capH + 16 <= columnH {
                        let areas = bundle.floats.allowedAreas(kind: .table, span: span, manuscript: table.placement)
                        offerFloat(HeldFloat(
                            kind: .table,
                            number: tblNo,
                            span: span,
                            areas: areas,
                            box: box,
                            caption: table.caption,
                            captionHeight: capH,
                            callOutPage: pages.count,
                            callOutColumn: colState.col,
                            figure: nil,
                            table: table
                        ))
                        break
                    }
                    if span, colState.col > 0 { newColumn() }
                    let headerRows = min(table.headerRows, tableGeo.rowPlans.count)
                    let firstRows = min(max(headerRows, 1) + 1, tableGeo.rowPlans.count)
                    let minTableH = TableLayout.height(of: tableGeo, rows: 0..<firstRows) + lineH * 2 + 16
                    if colState.inlineY - minTableH < colBottom() { newColumn() }
                    var capY = colState.inlineY
                    placeCaption(table.caption, prefix: prefix, y: &capY)
                    colState.inlineY = capY
                    colState.inlineY -= 8
                    var row = 0
                    let totalRows = tableGeo.rowPlans.count
                    var firstSlice = true
                    while row < totalRows {
                        var sliceEnd = row
                        var sliceH = 0.0
                        let repeatHeader = !firstSlice && headerRows > 0
                        let headerExtra = repeatHeader ? TableLayout.height(of: tableGeo, rows: 0..<headerRows) : 0
                        while sliceEnd < totalRows {
                            let next = TableLayout.height(of: tableGeo, rows: sliceEnd..<(sliceEnd + 1))
                            if sliceH > 0, colState.inlineY - (sliceH + headerExtra + next + 4) < colBottom() { break }
                            if sliceH == 0, colState.inlineY - (headerExtra + next + 4) < colBottom() { break }
                            sliceH += next
                            sliceEnd += 1
                        }
                        if sliceEnd == row {
                            newColumn()
                            continue
                        }
                        if sliceH > 0 { ensure(sliceH + headerExtra + 4) }
                        if span, firstSlice { colState.inlineY -= 4 }
                        let sliceX = span ? left : flow.colLeft(colState.col)
                        TableLayout.place(
                            table: table,
                            geometry: tableGeo,
                            x: sliceX,
                            yTop: &colState.inlineY,
                            lineH: lineH,
                            measurer: measurer,
                            glyphs: &glyphs,
                            rules: &rules,
                            fills: &fills,
                            rows: row..<sliceEnd,
                            repeatHeaderFrom: repeatHeader ? tableGeo : nil,
                            headerRows: repeatHeader ? headerRows : 0
                        )
                        row = sliceEnd
                        firstSlice = false
                        if row < totalRows { newColumn() }
                    }
                    if span { spanFloor = colState.inlineY }
                    colState.inlineY -= 6
                    snapGrid()
                }
            case .theorem(let kind, let body, let label):
                if vertical {
                    try emitEmbedded([.theorem(kind: kind, body: body, label: label)])
                } else {
                    if kind != .proof { thmNo += 1 }
                    let head: String = {
                        if kind == .proof { return "証明　" }
                        let n: Int
                        if bundle.theoremRules.perSection {
                            switch kind {
                            case .theorem: sectionThm += 1; n = sectionThm
                            case .lemma: sectionLem += 1; n = sectionLem
                            case .definition: sectionDef += 1; n = sectionDef
                            case .proof: n = 0
                            }
                            return bundle.theoremRules.runningLabel(kind: kind, section: secNo, index: n)
                        }
                        return bundle.theoremRules.runningLabel(kind: kind, section: secNo, index: thmNo)
                    }()
                    ensure(lineH * 2)
                    colState.inlineY -= 4
                    var inlines: [Inline] = [.text(head)]
                    inlines.append(contentsOf: body)
                    if kind == .proof { inlines.append(.text(" □")) }
                    let items = buildItems(inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                    let solved = Breaker.solve(items, lineWidth: colW)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                    for br in breaks {
                        if cols > 1 { takeGrid(lineH) } else { ensure(lineH); colState.inlineY -= lineH }
                        placeLine(items, br, x: flow.colLeft(colState.col), y: colState.inlineY, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                    }
                    colState.inlineY -= 6
                }
            case .acknowledgment(let paras):
                if vertical {
                    try emitEmbedded([.acknowledgment(paras)])
                } else {
                    takeGrid(lineH * 2)
                    place("謝辞", x: flow.colLeft(colState.col), y: colState.inlineY, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                    for para in paras {
                        let items = buildItems(para, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: true, textProfile: textProfile, hyphen: hyphenOpts)
                        let solved = Breaker.solve(items, lineWidth: colW)
                        let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                        for br in breaks {
                            takeGrid(lineH)
                            placeLine(items, br, x: flow.colLeft(colState.col), y: colState.inlineY, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                        }
                    }
                    colState.inlineY -= 6
                }
            case .appendix:
                if vertical {
                    inAppendix = true
                    appNo = 0
                    try emitEmbedded([.appendix])
                } else {
                    inAppendix = true
                    appNo = 0
                    takeGrid(lineH * 2)
                    place("付録", x: flow.colLeft(colState.col), y: colState.inlineY, size: defaultHeadingSize, measurer: measurer, role: .jpSans, into: &glyphs)
                }
            case .listing(let listing):
                if vertical {
                    try emitEmbedded([.listing(listing)])
                } else {
                    let mono = fontSize * 0.85
                    let lh = mono * 1.35
                    let listingBodyH = Double(listing.lines.count) * lh + 6
                    let capLines =
                        (listing.caption.japanese.isEmpty ? 0 : 1)
                        + (listing.caption.english.isEmpty ? 0 : (cols > 1 ? 1 : 1))
                    let capReserve = capLines > 0 ? lineH * Double(capLines) + 4 : 0
                    let blockH = capReserve + listingBodyH
                    if colState.inlineY - blockH < colBottom() {
                        newColumn()
                    }
                    if !listing.caption.japanese.isEmpty || !listing.caption.english.isEmpty {
                        var capY = colState.inlineY
                        placeCaption(listing.caption, prefix: "", y: &capY)
                        colState.inlineY = capY
                    }
                    for line in listing.lines {
                        ensure(lh)
                        colState.inlineY -= lh
                        let spans = listing.highlight ? Highlight.spans(line, lang: listing.lang) : [Highlight.Span(text: line, color: nil)]
                        var x = flow.colLeft(colState.col)
                        let lineStart = x
                        for span in spans {
                            for s in span.text.unicodeScalars {
                                let adv = fonts?.advance(of: s, size: mono, role: .mono) ?? measurer.advance(of: s, size: mono)
                                glyphs.append(PlacedGlyph(text: String(s), x: x, y: colState.inlineY, size: mono, ruby: false, role: .mono, color: span.color))
                                x += adv
                            }
                        }
                        let lineWidth = x - lineStart
                        let measureMax = flow.colLeft(colState.col) + colW
                        if lineWidth > colW + listingOverfullSlopPt {
                            overfullBoxes.append(OverfullBox(
                                pageIndex: pages.count,
                                x: lineStart,
                                y: colState.inlineY,
                                width: lineWidth,
                                measureMax: measureMax,
                                kind: "listing"
                            ))
                        }
                    }
                    colState.inlineY -= 6
                }
            case .algorithm(let alg):
                if vertical {
                    try emitEmbedded([.algorithm(alg)])
                } else {
                    algNo += 1
                    var capY = colState.inlineY
                    placeCaption(alg.caption, prefix: "Alg. \(algNo)　", y: &capY)
                    colState.inlineY = capY
                    let size = fontSize * 0.9
                    if !alg.input.isEmpty {
                        ensure(lineH)
                        colState.inlineY -= lineH
                        place("Input: \(alg.input)", x: flow.colLeft(colState.col), y: colState.inlineY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                    }
                    if !alg.output.isEmpty {
                        ensure(lineH)
                        colState.inlineY -= lineH
                        place("Output: \(alg.output)", x: flow.colLeft(colState.col), y: colState.inlineY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                    }
                    for (n, line) in alg.lines.enumerated() {
                        ensure(lineH)
                        colState.inlineY -= lineH
                        let trimmed = line.trimmingCharacters(in: .whitespaces)
                        var indent = 0.0
                        if trimmed.hasPrefix("if") || trimmed.hasPrefix("for") || trimmed.hasPrefix("while") { indent = 0 }
                        if line.hasPrefix("  ") { indent = size * 1.5 }
                        place("\(n + 1): ", x: flow.colLeft(colState.col), y: colState.inlineY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                        var x = flow.colLeft(colState.col) + size * 2 + indent
                        let tokens = trimmed.split(separator: " ", omittingEmptySubsequences: false)
                        for (ti, tok) in tokens.enumerated() {
                            let word = String(tok)
                            let key = ["for", "if", "while", "each", "return"].contains(word.replacingOccurrences(of: ":", with: ""))
                            let wordRole: FontRole = key ? .latinBold : .latinRoman
                            place(word, x: x, y: colState.inlineY, size: size, measurer: measurer, role: wordRole, into: &glyphs)
                            x += width(of: word, size: size, measurer: measurer, role: wordRole) + (ti + 1 < tokens.count ? size * 0.35 : 0)
                        }
                    }
                    colState.inlineY -= 6
                }
            }
        }

        if !vertical { flushHoldingFloats() }

        if ms.notesPolicy.endnote.placement == .document, !documentEndnoteOrder.isEmpty {
            if vertical {
                placeEndnotesVertical(documentEndnoteOrder)
            } else {
                placeEndnotes(documentEndnoteOrder)
            }
        }

        if !ms.footnotes.isEmpty {
            if vertical {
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
            } else {
                var ny = bottom + 8
                for fn in ms.footnotes.reversed() {
                    let text = inlinesPlain(fn.inlines)
                    place("\(fn.id) \(text)", x: flow.colLeft(0), y: ny, size: options.noteSize, measurer: measurer, into: &glyphs)
                    ny += 12
                }
            }
        }

        if vertical {
            if !glyphs.isEmpty || !rules.isEmpty || !fills.isEmpty || !images.isEmpty {
                flushPage()
            }
        } else {
            flushPage()
        }
        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: [])) }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: setup.blockProgression,
            overfullBoxes: overfullBoxes,
            pageBoxes: pageBoxes
        )
    }
}

