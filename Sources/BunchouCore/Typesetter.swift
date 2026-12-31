import Foundation

public struct PlacedGlyph: Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var size: Double
    public var ruby: Bool
    public var invisible: Bool = false
    public var role: FontRole = .jpSerif
    public var color: (Double, Double, Double)? = nil
    /// Clockwise degrees from trim coordinates; Latin in vertical lines uses −90 (JIS 4.7).
    public var rotationDeg: Double = 0
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedImage: Sendable {
    public var path: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var pdf: Bool = false
}

public struct PlacedRule: Sendable {
    public var x1: Double
    public var y: Double
    public var x2: Double
    public var y2: Double? = nil
    public var thickness: Double = 0.6
    public var dashed: Bool = false
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedFill: Sendable {
    public var points: [(x: Double, y: Double)]
    public var paint: MathFillPaint = .solid
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedPage: Sendable {
    public var glyphs: [PlacedGlyph]
    public var rules: [PlacedRule]
    public var fills: [PlacedFill] = []
    public var images: [PlacedImage] = []
}

public struct OverfullBox: Sendable {
    public var pageIndex: Int
    public var x: Double
    public var y: Double
    public var width: Double
    public var measureMax: Double
    public var kind: String

    public init(pageIndex: Int, x: Double, y: Double, width: Double, measureMax: Double, kind: String) {
        self.pageIndex = pageIndex
        self.x = x
        self.y = y
        self.width = width
        self.measureMax = measureMax
        self.kind = kind
    }
}

public struct LayoutResult: Sendable {
    public var pages: [PlacedPage]
    public var pageWidth: Double
    public var pageHeight: Double
    public var columns: Int
    public var blockProgression: BlockProgression = .horizontal
    public var overfullBoxes: [OverfullBox] = []
    public var decisionsIndependentOfPDF: Bool = true
    public var pageBoxes: PageBoxSet = PageBoxSet(
        mediaWidthPt: 595.28,
        mediaHeightPt: 841.89,
        trimWidthPt: 595.28,
        trimHeightPt: 841.89
    )
}

public struct LayoutOptions: Sendable {
    public var paper: String?
    public var columns: Int?
    public var marginTopMM: Double?
    public var marginBottomMM: Double?
    public var marginLeftMM: Double?
    public var marginRightMM: Double?
    public var columnGapMM: Double?
    public var fontSize: Double = 10.5
    public var lineHeight: Double = 16.5
    public var titleSize: Double = 16.02
    public var authorSize: Double = 10.5
    public var markSize: Double = 7.02
    public var noteSize: Double = 9
    public init() {}
}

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

    public static func layout(_ ms: Manuscript, fonts: FontSetMeasurer, options: LayoutOptions = LayoutOptions()) throws -> LayoutResult {
        try layout(ms, fonts: fonts, fallback: fonts, options: options)
    }

    static func layout(_ ms: Manuscript, fonts: FontSetMeasurer?, fallback measurer: TextMeasuring, options: LayoutOptions) throws -> LayoutResult {
        if ms.setup.blockProgression == .vertical {
            return try layoutVertical(ms, fonts: fonts, fallback: measurer, options: options)
        }
        let numbered = resolveRefs(ms)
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
        let cols = max(1, setup.columns)
        let gap = setup.columnGapMM * mm
        let colW = (right - left - gap * Double(cols - 1)) / Double(cols)
        let fontSize = setup.fontSize ?? body.fontSize
        let lineH = setup.lineHeight ?? body.lineHeight
        let ink = fontSize * 1.08
        if ink >= lineH {
            throw ParseError.message("字面が行送り以上")
        }
        let defaultHeadingSize = bundle.headingLevel1SizePt ?? (body.fontSize * 1.15)
        let textProfile = setup.textLayoutProfile
        let hyphenOpts: EnglishHyphenator.Options = {
            guard setup.hyphenationEnabled, textProfile != .jlreq else { return .off }
            if ProcessInfo.processInfo.environment["BUNCHOU_HYPHENATION"] == "0" {
                return .off
            }
            EnglishHyphenator.logSourceOnce()
            return EnglishHyphenator.Options(enabled: true)
        }()

        var pages: [PlacedPage] = []
        var glyphs: [PlacedGlyph] = []
        var rules: [PlacedRule] = []
        var fills: [PlacedFill] = []
        var images: [PlacedImage] = []
        let kihon = KihonFrame(left: left, right: right, top: top, bottom: bottom)
        var bodyLayoutStarted = false
        var documentEndnoteOrder: [String] = []
        var seenEndnotes: Set<String> = []
        let endnoteByID = Dictionary(uniqueKeysWithValues: ms.endnotes.map { ($0.id, $0) })
        var overfullBoxes: [OverfullBox] = []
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
        if let fixedRunningMark {
            runningMarkLive = fixedRunningMark
        }
        let bandInterpolation = BandLiteralInterpolationContext(title: ms.title)
        let folioRegistry = bundle.pageBands.folioStreamRegistry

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
                    if counts {
                        folioStreamOrdinals[streamId, default: 0] += 1
                    }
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
            spanFloor = nil
            runningMarkForShipout = runningMarkLive
        }

        func registerEndnoteMark(_ id: String) {
            if seenEndnotes.insert(id).inserted {
                documentEndnoteOrder.append(id)
            }
        }

        func placeEndnotes(_ ids: [String]) {
            guard !ids.isEmpty else { return }
            let size = body.referenceSize
            colY -= 4
            for id in ids {
                guard let note = endnoteByID[id] else { continue }
                let prefix = ms.notesPolicy.endnote.markDisplay(id: id) + "　"
                let prefixW = width(of: prefix, size: size, measurer: measurer)
                let items = buildItems(note.inlines, size: size, measurer: measurer, fonts: fonts, constants: constants, indent: false, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts)
                let solved = Breaker.solve(items, lineWidth: colW - prefixW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                for (bi, br) in breaks.enumerated() {
                    ensure(lineH)
                    colY -= lineH
                    if bi == 0 {
                        place(prefix, x: colLeft(col), y: colY, size: size, measurer: measurer, into: &glyphs)
                    }
                    placeLine(items, br, x: colLeft(col) + prefixW, y: colY, width: colW - prefixW, size: size, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                }
            }
            colY -= 4
        }

        var y = top
        let constants = MathTableLoader.load(fontPath: fonts?.measurer(.math).path ?? FontLocator.defaultSet()?.path(.math) ?? "")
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
        var col = 0
        var colY = bodyTop
        var spanFloor: Double? = nil
        let noteReserve: Double = Double(ms.footnotes.count) * 12
        let bottomBandLift = bundle.pageBands.bodyFloorLiftForBottomBandsPt()

        func colLeft(_ c: Int) -> Double { left + Double(c) * (colW + gap) }
        var bottomFloatLift = 0.0
        func colBottom() -> Double { bottom + noteReserve + 8 + bottomBandLift + bottomFloatLift }

        func columnTop() -> Double {
            if let floor = spanFloor { return floor }
            return pages.isEmpty && ms.title.title != nil ? bodyTop : top
        }

        var leftColumnEndY: Double? = nil

        var holding: [HeldFloat] = []
        var placingFloat = false

        func newColumn() {
            drainBottomFloats()
            if col == 0 { leftColumnEndY = colY }
            col += 1
            if col >= cols {
                flushPage()
                col = 0
                colY = top
                leftColumnEndY = nil
            } else {
                colY = columnTop()
            }
            bottomFloatLift = 0
            drainTopFloats()
        }

        func occupiedFloor() -> Double {
            if col > 0, let leftEnd = leftColumnEndY {
                return min(colY, leftEnd)
            }
            return colY
        }

        func startNextPage() {
            drainBottomFloats()
            flushPage()
            col = 0
            colY = top
            leftColumnEndY = nil
            bottomFloatLift = 0
            drainTopFloats()
        }

        func ensure(_ h: Double) {
            if colY - h < colBottom() { newColumn() }
        }

        func gridOrigin() -> Double { columnTop() }

        func snapGrid() {
            guard cols > 1 else { return }
            let origin = gridOrigin()
            let used = origin - colY
            if used <= 0.01 { return }
            let steps = ((used - 0.01) / lineH).rounded(.up)
            colY = origin - steps * lineH
        }

        func leaveOccupiedBaseline() {
            if abs(colY - columnTop()) > 0.5 {
                colY -= max(fontSize, 10)
            }
        }

        func takeGrid(_ need: Double) {
            snapGrid()
            let slots = max(1, Int(((need - 0.01) / lineH).rounded(.up)))
            ensure(Double(slots) * lineH)
            snapGrid()
            colY -= Double(slots) * lineH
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
                    if pinnedColumn == nil { newColumn(); y = colY } else { y = colBottom() + lineH }
                }
                let column = pinnedColumn ?? col
                y -= lineH
                place(prefix, x: colLeft(column), y: y, size: size, measurer: measurer, role: .jpSans, into: &glyphs)
                let items = buildItems(caption.japanese, size: size, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                placeLine(items, br, x: colLeft(column) + width(of: prefix, size: size, measurer: measurer), y: y, width: colW, size: size, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
            }
            if !caption.english.isEmpty {
                if y - lineH < colBottom() {
                    if pinnedColumn == nil { newColumn(); y = colY } else { y = colBottom() + lineH }
                }
                let column = pinnedColumn ?? col
                y -= cols > 1 ? lineH : lineH * 0.9
                let enPrefix = prefix.replacingOccurrences(of: "図", with: "Fig. ").replacingOccurrences(of: "表", with: "Table ")
                place(enPrefix, x: colLeft(column), y: y, size: size * 0.95, measurer: measurer, role: .latinItalic, into: &glyphs)
                let items = buildItems(caption.english, size: size * 0.95, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                placeLine(items, br, x: colLeft(column) + width(of: enPrefix, size: size * 0.95, measurer: measurer), y: y, width: colW, size: size * 0.95, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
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
            if let diagram = fig.diagramSource, !diagram.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let fonts {
                let figPol = ms.notesPolicy.figure
                let env = figPol.diagramEnvironment
                let wrapped = "\\begin{\(env)}\n\(diagram)\n\\end{\(env)}"
                let src = diagram.contains("\\begin{\(env)}") ? diagram : (figPol.wrapBareSource ? wrapped : diagram)
                let math = MathLayout.box(src, style: .display, size: fontSize, fonts: fonts, constants: constants)
                return FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: textW)
            }
            return FigureMeasure.rasterBox(figure: fig, columnWidth: colW, textWidth: textW)
        }

        func paintHeldFloat(_ item: HeldFloat, restoreY: Bool) {
            let savedY = colY
            let savedCol = col
            let span = item.span && cols > 1
            let bandW = span ? (right - left) : colW
            let x0 = span ? left : colLeft(col)
            if span {
                col = 0
                leftColumnEndY = nil
            }
            let captionSide: CaptionSide = item.kind == .figure ? bundle.floats.figureCaption : bundle.floats.tableCaption
            if captionSide == .above {
                var capY = colY
                placeCaption(item.caption, prefix: item.prefix, y: &capY, pinnedColumn: span ? 0 : col)
                colY = capY - 4
            }
            switch item.box.content {
            case .raster(let path):
                colY -= item.box.height
                let figX = x0 + max(0, (bandW - item.box.width) / 2)
                images.append(PlacedImage(path: path, x: figX, y: colY, width: item.box.width, height: item.box.height, pdf: ImageMetrics.isPDF(path)))
            case .drawing(let math, let scale):
                colY -= item.box.height
                let fx = x0 + max(0, (bandW - item.box.width) / 2)
                paintMath(math, x: fx, y: colY, scale: scale, into: &glyphs, rules: &rules, fills: &fills)
                colY -= item.box.depth
            case .table(let geometry):
                if let table = item.table {
                    TableLayout.place(
                        table: table, geometry: geometry, x: x0, yTop: &colY, lineH: lineH, measurer: measurer,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        rows: 0..<geometry.rowPlans.count, repeatHeaderFrom: nil, headerRows: 0
                    )
                }
            }
            if captionSide == .below {
                var capY = colY
                placeCaption(item.caption, prefix: item.prefix, y: &capY, pinnedColumn: span ? 0 : col)
                colY = capY
            }
            colY -= 8
            if span {
                spanFloor = colY
                col = 0
            } else if restoreY {
                colY = savedY
                col = savedCol
            } else {
                snapGrid()
            }
        }

        func atColumnTop() -> Bool {
            abs(colY - columnTop()) < 1.5
        }

        func canPlaceTop(_ item: HeldFloat) -> Bool {
            if item.span && cols > 1 {
                let pageTop = pages.isEmpty && ms.title.title != nil ? bodyTop : top
                return col == 0 && leftColumnEndY == nil && colY >= pageTop - 1.5 && (colY - colBottom()) >= item.totalHeight
            }
            return item.areas.top && (colY - colBottom()) >= item.totalHeight
        }

        func canPlaceBottom(_ item: HeldFloat) -> Bool {
            !item.span && item.areas.bottom && (colY - colBottom()) >= item.totalHeight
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
                        return (colY - colBottom() - used) >= candidate.totalHeight
                    }) {
                        batch.append(holding.remove(at: idx))
                        progressed = true
                        break
                    }
                }
            }
            guard !batch.isEmpty else { return }
            let saved = colY
            let floor = colBottom()
            let stackH = batch.reduce(0.0) { $0 + $1.totalHeight }
            var cursor = floor + stackH
            for item in batch {
                colY = cursor
                paintHeldFloat(item, restoreY: true)
                cursor -= item.totalHeight
            }
            bottomFloatLift += stackH
            colY = saved
        }

        func offerFloat(_ item: HeldFloat) {
            let blocked = holding.contains { $0.kind == item.kind }
            if !blocked, canPlaceTop(item), atColumnTop() || item.span {
                paintHeldFloat(item, restoreY: false)
                return
            }
            if !blocked, !item.span, item.areas.here, (colY - colBottom()) >= item.totalHeight {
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
                    } else if (colY - colBottom()) < item.totalHeight {
                        newColumn()
                    }
                    paintHeldFloat(item, restoreY: false)
                }
            }
        }

        drainTopFloats()

        for block in ms.blocks {
            if !bodyLayoutStarted {
                bodyLayoutStarted = true
            }
            snapGrid()
            switch block {
            case .heading(let level, let text, let hAlign, let hFontPt):
                let size = level == 1 ? (hFontPt ?? setup.headingFontSizePt ?? defaultHeadingSize) : body.fontSize
                let need = headingVerticalReserve(headingSize: size, lineH: lineH)
                if colY - need < colBottom() + lineH { newColumn() }
                takeGrid(need)
                let label = bundle.headingRules.format(text, level: level, inAppendix: inAppendix, section: &secNo, subsection: &subNo, appendix: &appNo)
                if bundle.theoremRules.perSection, level == 1, !inAppendix {
                    sectionThm = 0; sectionLem = 0; sectionDef = 0
                }
                let labelW = width(of: label, size: size, measurer: measurer)
                var hx = colLeft(col)
                switch hAlign {
                case .center: hx = colLeft(col) + max(0, (colW - labelW) / 2)
                case .right: hx = colLeft(col) + colW - labelW
                default: break
                }
                place(label, x: hx, y: colY, size: size, measurer: measurer, role: .jpSans, into: &glyphs)
                if level == 1, fixedRunningMark == nil {
                    runningMarkLive = label
                }
            case .paragraph(let inlines, let align):
                var paraEndnotes: [String] = []
                for inline in inlines {
                    if case .endnoteMark(let id) = inline {
                        registerEndnoteMark(id)
                        paraEndnotes.append(id)
                    }
                }
                let items = buildItems(inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: true, notesPolicy: ms.notesPolicy, textProfile: textProfile, hyphen: hyphenOpts)
                let solved = Breaker.solve(items, lineWidth: colW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                for br in breaks {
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
                        colY -= need
                    }
                    placeLine(items, br, x: colLeft(col), y: colY, width: colW, size: fontSize, align: align, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                }
                if cols <= 1 { colY -= 2 }
                if ms.notesPolicy.endnote.placement == .paragraph, !paraEndnotes.isEmpty {
                    var seen = Set<String>()
                    let ordered = paraEndnotes.filter { seen.insert($0).inserted }
                    placeEndnotes(ordered)
                }
            case .columnBreak:
                newColumn()
            case .figure(let fig):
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
                    callOutColumn: col,
                    figure: fig,
                    table: nil
                ))
            case .displayMath(let dm):
                eqNo += 1
                let box: MathBox
                if let fonts {
                    box = MathLayout.box(dm.source, style: .display, size: fontSize, fonts: fonts, constants: constants)
                } else {
                    box = MathBox(width: 0, height: fontSize, depth: 0, italic: 0, draws: [], fills: [])
                }
                let need = max(lineH * 1.6, box.height + box.depth + 10)
                ensure(need)
                colY -= box.height + 6
                let indent: Double = {
                    switch bundle.displayMathRules.placement {
                    case .indentOneEm: return fontSize
                    case .center: return max(0, (colW - box.width) / 2)
                    }
                }()
                let x = colLeft(col) + indent
                paintMath(box, x: x, y: colY, into: &glyphs, rules: &rules, fills: &fills)
                if dm.label != nil || true {
                    let num = "(\(eqNo))"
                    place(num, x: colLeft(col) + colW - width(of: num, size: fontSize, measurer: measurer), y: colY, size: fontSize, measurer: measurer, role: .latinRoman, into: &glyphs)
                }
                colY -= box.depth + 8
                snapGrid()
            case .list(let list):
                let listCursor = ListBaselineCursor(colY)
                ListLayout.paint(
                    list, left: colLeft(col), colW: colW, cursor: listCursor, advanceLine: {
                        if cols > 1 { takeGrid(lineH); listCursor.y = colY }
                        else { ensure(lineH); listCursor.y -= lineH; colY = listCursor.y }
                    },
                    fontSize: fontSize, lineH: lineH, textProfile: textProfile, language: setup.language,
                    hyphen: hyphenOpts, fonts: fonts, constants: constants, measurer: measurer,
                    glyphs: &glyphs, rules: &rules, fills: &fills
                )
                colY = listCursor.y - 4
                snapGrid()
            case .references(let refs):
                ensure(lineH * 2)
                colY -= lineH
                place("参考文献", x: colLeft(col), y: colY, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                colY -= 4
                for (idx, ref) in refs.enumerated() {
                    let label = bundle.referenceListRules.prefix(for: idx + 1)
                    let items = buildItems(ref, size: body.referenceSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                    let solved = Breaker.solve(items, lineWidth: colW - fontSize * 2)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                    for (bi, br) in breaks.enumerated() {
                        if cols > 1 { takeGrid(lineH) } else { ensure(lineH); colY -= lineH }
                        if bi == 0 {
                            place(label, x: colLeft(col), y: colY, size: body.referenceSize, measurer: measurer, into: &glyphs)
                        }
                        placeLine(items, br, x: colLeft(col) + fontSize * 2, y: colY, width: colW - fontSize * 2, size: body.referenceSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                    }
                }
                colY -= 6
            case .table(let table):
                tblNo += 1
                leaveOccupiedBaseline()
                let span = table.span && cols > 1
                let spanW = span ? (right - left) : colW
                let tableGeo = TableLayout.prepareGeometry(table: table, width: spanW, lineH: lineH, fontSize: fontSize, measurer: measurer, fonts: fonts, constants: constants)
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
                        callOutColumn: col,
                        figure: nil,
                        table: table
                    ))
                    break
                }
                if span, col > 0 { newColumn() }
                let headerRows = min(table.headerRows, tableGeo.rowPlans.count)
                let firstRows = min(max(headerRows, 1) + 1, tableGeo.rowPlans.count)
                let minTableH = TableLayout.height(of: tableGeo, rows: 0..<firstRows) + lineH * 2 + 16
                if colY - minTableH < colBottom() { newColumn() }
                var capY = colY
                placeCaption(table.caption, prefix: prefix, y: &capY)
                colY = capY
                colY -= 8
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
                        if sliceH > 0, colY - (sliceH + headerExtra + next + 4) < colBottom() { break }
                        if sliceH == 0, colY - (headerExtra + next + 4) < colBottom() { break }
                        sliceH += next
                        sliceEnd += 1
                    }
                    if sliceEnd == row {
                        newColumn()
                        continue
                    }
                    if sliceH > 0 { ensure(sliceH + headerExtra + 4) }
                    if span, firstSlice { colY -= 4 }
                    let sliceX = span ? left : colLeft(col)
                    TableLayout.place(
                        table: table,
                        geometry: tableGeo,
                        x: sliceX,
                        yTop: &colY,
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
                if span { spanFloor = colY }
                colY -= 6
                snapGrid()
            case .theorem(let kind, let body, _):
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
                colY -= 4
                var inlines: [Inline] = [.text(head)]
                inlines.append(contentsOf: body)
                if kind == .proof { inlines.append(.text(" □")) }
                let items = buildItems(inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let solved = Breaker.solve(items, lineWidth: colW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                for br in breaks {
                    if cols > 1 { takeGrid(lineH) } else { ensure(lineH); colY -= lineH }
                    placeLine(items, br, x: colLeft(col), y: colY, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                }
                colY -= 6
            case .acknowledgment(let paras):
                takeGrid(lineH * 2)
                place("謝辞", x: colLeft(col), y: colY, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                for para in paras {
                    let items = buildItems(para, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: true, textProfile: textProfile, hyphen: hyphenOpts)
                    let solved = Breaker.solve(items, lineWidth: colW)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                    for br in breaks {
                        takeGrid(lineH)
                        placeLine(items, br, x: colLeft(col), y: colY, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                    }
                }
                colY -= 6
            case .appendix:
                inAppendix = true
                appNo = 0
                takeGrid(lineH * 2)
                place("付録", x: colLeft(col), y: colY, size: defaultHeadingSize, measurer: measurer, role: .jpSans, into: &glyphs)
            case .listing(let listing):
                let mono = fontSize * 0.85
                let lh = mono * 1.35
                let listingBodyH = Double(listing.lines.count) * lh + 6
                let capLines =
                    (listing.caption.japanese.isEmpty ? 0 : 1)
                    + (listing.caption.english.isEmpty ? 0 : (cols > 1 ? 1 : 1))
                let capReserve = capLines > 0 ? lineH * Double(capLines) + 4 : 0
                let blockH = capReserve + listingBodyH
                if colY - blockH < colBottom() {
                    newColumn()
                }
                if !listing.caption.japanese.isEmpty || !listing.caption.english.isEmpty {
                    var capY = colY
                    placeCaption(listing.caption, prefix: "", y: &capY)
                    colY = capY
                }
                for line in listing.lines {
                    ensure(lh)
                    colY -= lh
                    let spans = listing.highlight ? Highlight.spans(line, lang: listing.lang) : [Highlight.Span(text: line, color: nil)]
                    var x = colLeft(col)
                    let lineStart = x
                    for span in spans {
                        for s in span.text.unicodeScalars {
                            let adv = fonts?.advance(of: s, size: mono, role: .mono) ?? measurer.advance(of: s, size: mono)
                            glyphs.append(PlacedGlyph(text: String(s), x: x, y: colY, size: mono, ruby: false, role: .mono, color: span.color))
                            x += adv
                        }
                    }
                    let lineWidth = x - lineStart
                    let measureMax = colLeft(col) + colW
                    if lineWidth > colW + listingOverfullSlopPt {
                        overfullBoxes.append(OverfullBox(
                            pageIndex: pages.count,
                            x: lineStart,
                            y: colY,
                            width: lineWidth,
                            measureMax: measureMax,
                            kind: "listing"
                        ))
                    }
                }
                colY -= 6
            case .algorithm(let alg):
                algNo += 1
                var capY = colY
                placeCaption(alg.caption, prefix: "Alg. \(algNo)　", y: &capY)
                colY = capY
                let size = fontSize * 0.9
                if !alg.input.isEmpty {
                    ensure(lineH)
                    colY -= lineH
                    place("Input: \(alg.input)", x: colLeft(col), y: colY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                }
                if !alg.output.isEmpty {
                    ensure(lineH)
                    colY -= lineH
                    place("Output: \(alg.output)", x: colLeft(col), y: colY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                }
                for (n, line) in alg.lines.enumerated() {
                    ensure(lineH)
                    colY -= lineH
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    var indent = 0.0
                    if trimmed.hasPrefix("if") || trimmed.hasPrefix("for") || trimmed.hasPrefix("while") { indent = 0 }
                    if line.hasPrefix("  ") { indent = size * 1.5 }
                    place("\(n + 1): ", x: colLeft(col), y: colY, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                    var x = colLeft(col) + size * 2 + indent
                    let tokens = trimmed.split(separator: " ", omittingEmptySubsequences: false)
                    for (ti, tok) in tokens.enumerated() {
                        let word = String(tok)
                        let key = ["for", "if", "while", "each", "return"].contains(word.replacingOccurrences(of: ":", with: ""))
                        let wordRole: FontRole = key ? .latinBold : .latinRoman
                        place(word, x: x, y: colY, size: size, measurer: measurer, role: wordRole, into: &glyphs)
                        x += width(of: word, size: size, measurer: measurer, role: wordRole) + (ti + 1 < tokens.count ? size * 0.35 : 0)
                    }
                }
                colY -= 6
            }
        }

        flushHoldingFloats()

        if ms.notesPolicy.endnote.placement == .document, !documentEndnoteOrder.isEmpty {
            placeEndnotes(documentEndnoteOrder)
        }

        if !ms.footnotes.isEmpty {
            var ny = bottom + 8
            for fn in ms.footnotes.reversed() {
                let text = inlinesPlain(fn.inlines)
                place("\(fn.id) \(text)", x: colLeft(0), y: ny, size: options.noteSize, measurer: measurer, into: &glyphs)
                ny += 12
            }
        }

        flushPage()
        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [])) }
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

    static func splitMark(_ s: String) -> (String, String?) {
        if let last = s.last, "†‡*".contains(last) {
            return (String(s.dropLast()), String(last))
        }
        return (s, nil)
    }

    static func placeAuthorRow(_ items: [String], y: Double, size: Double, markSize: Double, left: Double, right: Double, measurer: TextMeasuring, into glyphs: inout [PlacedGlyph]) {
        guard !items.isEmpty else { return }
        let widths = items.map { item -> Double in
            let (n, m) = splitMark(item)
            return width(of: n, size: size, measurer: measurer) + (m == nil ? 0 : markSize) + size
        }
        let total = widths.reduce(0, +)
        var x = left + max(0, (right - left - total) / 2)
        for item in items {
            let (n, m) = splitMark(item)
            place(n, x: x, y: y, size: size, measurer: measurer, into: &glyphs)
            x += width(of: n, size: size, measurer: measurer)
            if let m {
                place(m, x: x, y: y + size * 0.35, size: markSize, measurer: measurer, into: &glyphs)
                x += markSize
            }
            x += size
        }
    }

    static func width(of text: String, size: Double, measurer: TextMeasuring, role: FontRole = .jpSerif) -> Double {
        text.unicodeScalars.reduce(0) { sum, s in
            let r: FontRole = Classes.usesJapaneseFont(s) ? (role == .jpSans ? .jpSans : .jpSerif) : (role == .jpSerif || role == .jpSans ? .latinRoman : role)
            if let fonts = measurer as? FontSetMeasurer {
                return sum + fonts.advance(of: s, size: size, role: r)
            }
            return sum + measurer.advance(of: s, size: size)
        }
    }

    static func place(_ text: String, x: Double, y: Double, size: Double, measurer: TextMeasuring, role: FontRole = .jpSerif, into glyphs: inout [PlacedGlyph]) {
        var cx = x
        for s in text.unicodeScalars {
            let r: FontRole = Classes.usesJapaneseFont(s) ? (role == .jpSans ? .jpSans : .jpSerif) : (role == .jpSerif || role == .jpSans ? .latinRoman : role)
            let adv: Double
            if let fonts = measurer as? FontSetMeasurer {
                adv = fonts.advance(of: s, size: size, role: r)
            } else {
                adv = measurer.advance(of: s, size: size)
            }
            glyphs.append(PlacedGlyph(text: String(s), x: cx, y: y, size: size, ruby: false, role: r))
            cx += adv
        }
    }

    static func inlinesPlain(_ inlines: [Inline]) -> String {
        inlines.map {
            switch $0 {
            case .text(let t): return t
            case .ruby(let b, let r, _): return b + "《" + r.replacingOccurrences(of: "|", with: "") + "》"
            case .kenten(let t): return t
            case .noteMark(let id): return id
            case .endnoteMark(let id): return "＊" + id
            case .warichu(let u, let l): return "〔\(u)｜\(l)〕"
            case .tatechuyoko(let t): return "〖\(t)〗"
            case .math(let s): return s
            case .citation(let id): return "[" + id + "]"
            case .xref(let id): return id
            }
        }.joined()
    }

    public static func buildItems(_ inlines: [Inline], size: Double, measurer: TextMeasuring, indent: Bool) -> [BoxItem] {
        buildItems(inlines, size: size, measurer: measurer, fonts: measurer as? FontSetMeasurer, constants: MathTableLoader.fallback(), indent: indent, textProfile: .jlreq, hyphen: .off)
    }

    static func buildItems(
        _ inlines: [Inline],
        size: Double,
        measurer: TextMeasuring,
        fonts: FontSetMeasurer?,
        constants: MathConstants,
        indent: Bool,
        notesPolicy: NotesPolicy = .standard,
        textProfile: TextLayoutProfile = .jlreq,
        hyphen: EnglishHyphenator.Options = .off
    ) -> [BoxItem] {
        var items: [BoxItem] = []
        if indent {
            items.append(BoxItem(kind: .box, width: size, glyph: GlyphRun(text: "", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)))
        }
        var prevClass: CharClass? = nil
        func addScalar(_ s: Unicode.Scalar, ruby: String?, kenten: Bool, note: Bool, rubySize: Double, rubySpan: Int = 1, glyphSize: Double? = nil, rise: Double = 0) {
            let cls = Classes.classify(s)
            let drawSize = glyphSize ?? size
            var startPen = 0.0
            let charMode = TextLayoutProfileResolution.layoutMode(for: cls, profile: textProfile)
            if prevClass != nil, charMode == .jlreq {
                if Spacing.forbidsLineStart(cls) || s == "ー" || s == "々" {
                    startPen = cls == .smallKana ? 150 : Breaker.infinity
                }
                if cls == .western && (s == "." || s == "," || s == ";" || s == ":") {
                    startPen = max(startPen, Breaker.infinity)
                }
                if startPen > 0 {
                    if let last = items.last, last.kind == .penalty, last.penalty == 0, !last.flagged {
                        items.removeLast()
                    }
                    items.append(BoxItem(kind: .penalty, penalty: startPen))
                }
            }
            if let p = prevClass, let g = Spacing.glue(p, cls) {
                items.append(BoxItem(kind: .glue, width: g.width * size, stretch: g.stretch * size, shrink: g.shrink * size))
            }
            let em = Classes.boxEm(cls) ?? (measurer.advance(of: s, size: drawSize) / drawSize)
            let w = em * drawSize
            items.append(BoxItem(kind: .box, width: w, glyph: GlyphRun(text: String(s), size: drawSize, offsetEm: Classes.glyphOffsetEm(cls), ruby: ruby, rubySize: rubySize, rubySpan: rubySpan, kenten: kenten, note: note, rise: rise)))
            if let p = prevClass {
                let prevMode = TextLayoutProfileResolution.layoutMode(for: p, profile: textProfile)
                var pen = 0.0
                if prevMode == .jlreq, Spacing.forbidsLineEnd(p) {
                    pen = Breaker.infinity
                }
                if westernWordContinues(prev: p, next: cls, scalar: s) {
                    pen = max(pen, Breaker.infinity)
                }
                if pen > 0 {
                    items.append(BoxItem(kind: .penalty, penalty: pen))
                } else if startPen == 0 && (cls == .space || s == "-" || s == "‐" || Classes.isWaji(cls)) {
                    items.append(BoxItem(kind: .penalty, penalty: 0))
                }
            }
            prevClass = cls
        }

        func emitWesternWord(_ word: String) {
            let breaks = hyphen.enabled ? Set(EnglishHyphenator.breakIndices(in: word, options: hyphen)) : []
            var charIndex = 0
            for s in word.unicodeScalars {
                addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                charIndex += 1
                if breaks.contains(charIndex) {
                    items.append(BoxItem(kind: .penalty, penalty: 50, flagged: true))
                }
            }
        }

        func emitText(_ t: String) {
            let useWesternWords = textProfile == .western || textProfile == .mixed
            guard useWesternWords else {
                for s in t.unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                }
                return
            }
            let scalars = Array(t.unicodeScalars)
            var i = 0
            while i < scalars.count {
                let s = scalars[i]
                let cls = Classes.classify(s)
                if cls == .western, s != "-", s != "‐" {
                    var j = i
                    while j < scalars.count {
                        let sj = scalars[j]
                        if Classes.classify(sj) == .western, sj != "-", sj != "‐" {
                            j += 1
                        } else {
                            break
                        }
                    }
                    emitWesternWord(String(String.UnicodeScalarView(scalars[i ..< j])))
                    i = j
                } else {
                    addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                    i += 1
                }
            }
        }

        func widenIfRubyLonger(_ ruby: String, rubySize: Double, baseCount: Int) {
            let rubyW = ruby.unicodeScalars.reduce(0.0) { $0 + measurer.advance(of: $1, size: rubySize) }
            var boxIdx: [Int] = []
            var i = items.count - 1
            while i >= 0 && boxIdx.count < baseCount {
                if items[i].kind == .box { boxIdx.append(i) }
                i -= 1
            }
            boxIdx.reverse()
            guard boxIdx.count == baseCount, baseCount > 0 else { return }
            let baseW = boxIdx.reduce(0.0) { $0 + items[$1].width }
            let extra = rubyW - baseW
            guard extra > 0.01 else { return }
            let sideShare = extra / Double(2 * baseCount)
            let innerShare = 2 * sideShare
            items[boxIdx[0]].width += sideShare
            if var g = items[boxIdx[0]].glyph {
                g.offsetEm += sideShare / size
                items[boxIdx[0]].glyph = g
            }
            items[boxIdx[baseCount - 1]].width += sideShare
            if baseCount > 1 {
                for k in stride(from: baseCount - 2, through: 0, by: -1) {
                    items.insert(BoxItem(kind: .glue, width: innerShare, stretch: 0, shrink: 0), at: boxIdx[k] + 1)
                }
            }
        }

        for inline in inlines {
            switch inline {
            case .text(let t):
                emitText(t)
            case .ruby(let base, let ruby, let kind):
                let rubySize = size / 2
                switch kind {
                case .mono:
                    for s in base.unicodeScalars {
                        addScalar(s, ruby: ruby, kenten: false, note: false, rubySize: rubySize, rubySpan: 1)
                        widenIfRubyLonger(ruby, rubySize: rubySize, baseCount: 1)
                    }
                case .group:
                    let scalars = Array(base.unicodeScalars)
                    for (i, s) in scalars.enumerated() {
                        addScalar(s, ruby: i == 0 ? ruby : nil, kenten: false, note: false, rubySize: rubySize, rubySpan: i == 0 ? scalars.count : 0)
                        if i + 1 < scalars.count {
                            items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                        }
                    }
                    widenIfRubyLonger(ruby, rubySize: rubySize, baseCount: scalars.count)
                case .jukugo:
                    let parts = ruby.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                    let bases = Array(base)
                    let longRuby = parts.contains { $0.unicodeScalars.count >= 3 }
                    if longRuby {
                        let joined = parts.joined()
                        let scalars = Array(base.unicodeScalars)
                        for (i, s) in scalars.enumerated() {
                            addScalar(s, ruby: i == 0 ? joined : nil, kenten: false, note: false, rubySize: rubySize, rubySpan: i == 0 ? scalars.count : 0)
                            if i + 1 < scalars.count {
                                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                            }
                        }
                        widenIfRubyLonger(joined, rubySize: rubySize, baseCount: scalars.count)
                    } else {
                        for (i, ch) in bases.enumerated() {
                            let r = i < parts.count ? parts[i] : ""
                            addScalar(ch.unicodeScalars.first!, ruby: r, kenten: false, note: false, rubySize: rubySize, rubySpan: 1)
                            widenIfRubyLonger(r, rubySize: rubySize, baseCount: 1)
                        }
                    }
                }
            case .kenten(let t):
                for s in t.unicodeScalars {
                    addScalar(s, ruby: nil, kenten: true, note: false, rubySize: size / 2)
                }
            case .noteMark(let id):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                for s in id.unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
                }
            case .endnoteMark(let id):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                for s in notesPolicy.endnote.markDisplay(id: id).unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
                }
            case .tatechuyoko(let digits):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                var glyph = GlyphRun(text: " ", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)
                glyph.tatechuyoko = digits
                items.append(BoxItem(kind: .box, width: size, glyph: glyph, height: size * 0.35, depth: size * 0.15))
                prevClass = .ideograph
            case .warichu(let upper, let lower):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                let rowSize = size * 0.48
                let colCount = max(upper.count, lower.count, 1)
                var boxW = 0.0
                for c in 0..<colCount {
                    let u = c < upper.count ? upper[upper.index(upper.startIndex, offsetBy: c)] : " "
                    let l = c < lower.count ? lower[lower.index(lower.startIndex, offsetBy: c)] : " "
                    let uw = measurer.advance(of: u.unicodeScalars.first ?? " ", size: rowSize)
                    let lw = measurer.advance(of: l.unicodeScalars.first ?? " ", size: rowSize)
                    boxW += max(uw, lw)
                }
                var glyph = GlyphRun(text: " ", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)
                glyph.warichuUpper = upper
                glyph.warichuLower = lower
                items.append(BoxItem(kind: .box, width: max(boxW, size * 0.5), glyph: glyph, height: size * 0.52, depth: size * 0.48))
                prevClass = .ideograph
            case .math(let src):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                if let fonts {
                    let box = MathLayout.box(src, style: .text, size: size, fonts: fonts, constants: constants)
                    var glyph = GlyphRun(text: " ", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)
                    glyph.math = box
                    glyph.role = .math
                    items.append(BoxItem(kind: .box, width: box.width, glyph: glyph, height: box.height, depth: box.depth))
                } else {
                    for s in src.unicodeScalars {
                        addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                    }
                }
                prevClass = .western
            case .citation(let id):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                for s in ("[" + id + "]").unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
                }
            case .xref(let id):
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                for s in id.unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                }
            }
        }
        items.append(BoxItem(kind: .glue, width: 0, stretch: 10000, shrink: 0))
        items.append(BoxItem(kind: .penalty, penalty: -Breaker.infinity))
        return items
    }

    static func westernWordContinues(prev: CharClass, next: CharClass, scalar: Unicode.Scalar) -> Bool {
        prev == .western && next == .western && scalar != "-" && scalar != "‐"
    }

    static func appendCopyableRuby(_ ruby: String, x: Double, y: Double, size: Double, into glyphs: inout [PlacedGlyph]) {
        var ix = x
        let step = 0.2
        let copySize = size * 0.01
        glyphs.append(PlacedGlyph(text: "《", x: ix, y: y, size: copySize, ruby: true, invisible: true))
        ix += step
        for rs in ruby.unicodeScalars where String(rs) != "|" {
            glyphs.append(PlacedGlyph(text: String(rs), x: ix, y: y, size: copySize, ruby: true, invisible: true))
            ix += step
        }
        glyphs.append(PlacedGlyph(text: "》", x: ix, y: y, size: copySize, ruby: true, invisible: true))
    }

    static func headingVerticalReserve(headingSize: Double, lineH: Double) -> Double {
        let rows = max(2, Int((headingSize / lineH).rounded(.up)) + 1)
        return Double(rows) * lineH
    }

    static func placeLine(_ items: [BoxItem], _ br: LineBreak, x: Double, y: Double, width: Double, size: Double, align: TextAlign = .justify, measurer: TextMeasuring, into glyphs: inout [PlacedGlyph], rules: inout [PlacedRule], fills: inout [PlacedFill]) {
        guard br.end >= br.start, br.start < items.count else { return }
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
            if natural < width, stretch > 0 { ratio = (width - natural) / stretch }
            if natural > width, shrink > 0 { ratio = (width - natural) / shrink }
        }
        var cx = x
        if align == .center {
            cx = x + max(0, (width - natural) / 2)
        } else if align == .right {
            cx = x + max(0, width - natural)
        }
        for i in br.start...end {
            let it = items[i]
            if it.kind == .glue {
                var g = it.width
                if ratio >= 0 { g += ratio * it.stretch } else { g += ratio * it.shrink }
                cx += g
            } else if it.kind == .box, let g = it.glyph, g.math != nil {
                paintMath(g.math!, x: cx, y: y, into: &glyphs, rules: &rules, fills: &fills)
                cx += it.width
            } else if it.kind == .box, let g = it.glyph, g.warichuUpper != nil || g.warichuLower != nil {
                let upper = g.warichuUpper ?? ""
                let lower = g.warichuLower ?? ""
                let rowSize = size * 0.48
                let colCount = max(upper.count, lower.count, 1)
                var ux = cx
                for c in 0..<colCount {
                    var colW = size * 0.25
                    if c < upper.count {
                        let ch = String(upper[upper.index(upper.startIndex, offsetBy: c)])
                        let uw = measurer.advance(of: ch.unicodeScalars.first ?? " ", size: rowSize)
                        colW = max(colW, uw)
                        glyphs.append(PlacedGlyph(text: ch, x: ux, y: y + size * 0.48, size: rowSize, ruby: false, role: .jpSerif))
                    }
                    if c < lower.count {
                        let ch = String(lower[lower.index(lower.startIndex, offsetBy: c)])
                        let lw = measurer.advance(of: ch.unicodeScalars.first ?? " ", size: rowSize)
                        colW = max(colW, lw)
                        glyphs.append(PlacedGlyph(text: ch, x: ux, y: y + size * 0.02, size: rowSize, ruby: false, role: .jpSerif))
                    }
                    ux += colW
                }
                cx += it.width
            } else if it.kind == .box, let g = it.glyph, !g.text.isEmpty {
                let gx = cx + g.offsetEm * size
                let role: FontRole = Classes.usesJapaneseFont(g.text.unicodeScalars.first ?? " ") ? .jpSerif : .latinRoman
                if g.note {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx, y: y + size * 0.35, size: size * 0.6, ruby: false, role: role))
                } else {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx, y: y + g.rise, size: g.size, ruby: false, role: g.role == .jpSerif ? role : g.role))
                }
                if let ruby = g.ruby, !ruby.isEmpty {
                    let rsize = g.rubySize
                    var span = it.width
                    var remain = max(g.rubySpan, 1) - 1
                    var j = i + 1
                    while remain > 0, j <= end {
                        if items[j].kind == .box {
                            span += items[j].width
                            remain -= 1
                        } else if items[j].kind == .glue {
                            span += items[j].width
                        }
                        j += 1
                    }
                    let rubyScalars = ruby.unicodeScalars.filter { $0 != "|" }
                    let rw = rubyScalars.reduce(0.0) { $0 + measurer.advance(of: $1, size: rsize) }
                    var rx = cx + (span - rw) / 2
                    for rs in rubyScalars {
                        glyphs.append(PlacedGlyph(text: String(rs), x: rx, y: y + size * 0.92, size: rsize, ruby: true))
                        rx += measurer.advance(of: rs, size: rsize)
                    }
                    appendCopyableRuby(ruby, x: cx + it.width, y: y, size: size, into: &glyphs)
                }
                if g.kenten {
                    glyphs.append(PlacedGlyph(text: "•", x: cx + it.width / 2 - size * 0.15, y: y + size * 0.95, size: size / 2, ruby: true))
                }
                cx += it.width
            }
        }
        if br.end < items.count, items[br.end].kind == .penalty, items[br.end].flagged {
            place("-", x: cx, y: y, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
        }
    }

    static func paintMath(_ box: MathBox, x: Double, y: Double, scale: Double = 1, into glyphs: inout [PlacedGlyph], rules: inout [PlacedRule], fills: inout [PlacedFill]) {
        func mapClip(_ clip: [[(x: Double, y: Double)]]) -> [[(x: Double, y: Double)]] {
            clip.map { poly in poly.map { (x: x + $0.x * scale, y: y + $0.y * scale) } }
        }
        for fill in box.fills where fill.points.count >= 3 {
            fills.append(PlacedFill(
                points: fill.points.map { (x: x + $0.x * scale, y: y + $0.y * scale) },
                paint: fill.paint,
                clip: mapClip(fill.clip)
            ))
        }
        for d in box.draws {
            let clip = mapClip(d.clip)
            switch d.kind {
            case .glyph(let text, let role, let size):
                glyphs.append(PlacedGlyph(text: text, x: x + d.x * scale, y: y + d.y * scale, size: size * scale, ruby: false, role: role, clip: clip))
            case .rule(let width, let thickness):
                rules.append(PlacedRule(x1: x + d.x * scale, y: y + d.y * scale, x2: x + (d.x + width) * scale, y2: y + d.y * scale, thickness: thickness * scale, clip: clip))
            case .line(let x2, let y2, let thickness, let dashed):
                rules.append(PlacedRule(x1: x + d.x * scale, y: y + d.y * scale, x2: x + x2 * scale, y2: y + y2 * scale, thickness: thickness * scale, dashed: dashed, clip: clip))
            }
        }
    }

    static func placeWrapped(_ text: String, x: Double, width: Double, y startY: Double, size: Double, lineH: Double, measurer: TextMeasuring, role: FontRole = .jpSerif, into glyphs: inout [PlacedGlyph]) -> Double {
        var y = startY
        var line = ""
        var lineW = 0.0
        func flush() {
            if line.isEmpty { return }
            y -= lineH
            place(line, x: x, y: y, size: size, measurer: measurer, role: role, into: &glyphs)
            line = ""
            lineW = 0
        }
        func isLatinWordChar(_ ch: Character) -> Bool {
            ch.unicodeScalars.allSatisfy {
                Classes.classify($0) == .western && $0 != "-" && $0 != "‐"
            }
        }
        var i = text.startIndex
        while i < text.endIndex {
            var j = text.index(after: i)
            if isLatinWordChar(text[i]) {
                while j < text.endIndex, isLatinWordChar(text[j]) {
                    j = text.index(after: j)
                }
            }
            let unit = String(text[i..<j])
            let w = unit.reduce(0.0) { $0 + widthOfChar($1, size: size, measurer: measurer) }
            if lineW + w > width, !line.isEmpty { flush() }
            line += unit
            lineW += w
            i = j
        }
        flush()
        return y
    }

    static func widthOfChar(_ ch: Character, size: Double, measurer: TextMeasuring) -> Double {
        ch.unicodeScalars.reduce(0) { $0 + measurer.advance(of: $1, size: size) }
    }

    static func resolveRefs(_ ms: Manuscript) -> Manuscript {
        var map: [String: String] = [:]
        var eq = 0, fig = 0, tbl = 0, alg = 0, thm = 0
        var sec = 0
        var sectionThm = 0, sectionLem = 0, sectionDef = 0
        let theoremRules = StyleRegistry.resolvedBundle(for: ms.setup.style)?.theoremRules
        let perSection = theoremRules?.perSection == true
        var blocks = ms.blocks
        for block in blocks {
            switch block {
            case .heading(let level, _, _, _):
                if level == 1 {
                    sec += 1
                    sectionThm = 0; sectionLem = 0; sectionDef = 0
                }
            case .displayMath(let dm):
                eq += 1
                if let label = dm.label { map[label] = "式(\(eq))" }
            case .figure(let f):
                fig += 1
                if let label = f.label { map[label] = "図\(fig)" }
            case .table(let t):
                tbl += 1
                if let label = t.label { map[label] = "表\(tbl)" }
            case .algorithm:
                alg += 1
            case .theorem(let kind, _, let label):
                if kind != .proof {
                    thm += 1
                    if let label {
                        if perSection, let rules = theoremRules {
                            let n: Int
                            switch kind {
                            case .theorem: sectionThm += 1; n = sectionThm
                            case .lemma: sectionLem += 1; n = sectionLem
                            case .definition: sectionDef += 1; n = sectionDef
                            case .proof: n = 0
                            }
                            map[label] = rules.xrefLabel(kind: kind, section: sec, index: n)
                        } else if let rules = theoremRules {
                            map[label] = rules.xrefLabel(kind: kind, section: sec, index: thm)
                        }
                    }
                }
            default: break
            }
        }
        _ = alg
        func rewrite(_ inlines: [Inline]) -> [Inline] {
            inlines.map { inline in
                if case .xref(let id) = inline {
                    return .text(map[id] ?? id)
                }
                return inline
            }
        }
        func rewriteBlock(_ block: Block) -> Block {
            switch block {
            case .paragraph(let i, let align): return .paragraph(rewrite(i), align: align)
            case .theorem(let k, let b, let l): return .theorem(kind: k, body: rewrite(b), label: l)
            case .acknowledgment(let paras): return .acknowledgment(paras.map(rewrite))
            case .list(let list): return .list(rewriteList(list))
            default: return block
            }
        }
        func rewriteList(_ list: ListBlock) -> ListBlock {
            ListBlock(
                kind: list.kind,
                tightness: list.tightness,
                items: list.items.map { item in
                    let marker: ListMarker = {
                        if case .term(let t) = item.marker { return .term(rewrite(t)) }
                        return item.marker
                    }()
                    return ListItem(marker: marker, blocks: item.blocks.map(rewriteBlock))
                }
            )
        }
        blocks = blocks.map(rewriteBlock)
        return Manuscript(
            setup: ms.setup,
            title: ms.title,
            bandLiterals: ms.bandLiterals,
            blocks: blocks,
            footnotes: ms.footnotes,
            endnotes: ms.endnotes,
            notesPolicy: ms.notesPolicy,
            preambleFlags: ms.preambleFlags
        )
    }
}

enum Highlight {
    struct Span { var text: String; var color: (Double, Double, Double)? }
    static let keywords: Set<String> = ["func", "let", "var", "if", "else", "for", "while", "return", "in", "switch", "case", "import", "struct", "enum", "class", "true", "false", "nil"]

    static func spans(_ line: String, lang: String) -> [Span] {
        _ = lang
        var out: [Span] = []
        var cur = ""
        var i = line.startIndex
        func flush(_ color: (Double, Double, Double)?) {
            if !cur.isEmpty { out.append(Span(text: cur, color: color)); cur = "" }
        }
        while i < line.endIndex {
            let c = line[i]
            if c == "\"" {
                flush(nil)
                var s = "\""
                i = line.index(after: i)
                while i < line.endIndex {
                    s.append(line[i])
                    if line[i] == "\"" { i = line.index(after: i); break }
                    i = line.index(after: i)
                }
                out.append(Span(text: s, color: (0.1, 0.45, 0.2)))
                continue
            }
            if c.isLetter || c == "_" {
                flush(nil)
                var w = ""
                while i < line.endIndex, line[i].isLetter || line[i].isNumber || line[i] == "_" {
                    w.append(line[i]); i = line.index(after: i)
                }
                out.append(Span(text: w, color: keywords.contains(w) ? (0.15, 0.2, 0.65) : nil))
                continue
            }
            cur.append(c)
            i = line.index(after: i)
        }
        flush(nil)
        return out
    }
}
