import Foundation

/// Single-column horizontal strip; reuses Typesetter helpers without re-entering `layout`.
enum HorizontalStripPlacer {
    static func compose(
        blocks: [Block],
        measureWidth: Double,
        manuscript: Manuscript,
        bundle: StyleBundle,
        fonts: FontSetMeasurer?,
        measurer: TextMeasuring,
        options: LayoutOptions,
        eqNo: inout Int
    ) throws -> EmbeddedHorizontalLayout.Fragment {
        _ = options
        let body = bundle.body
        let setup = manuscript.setup
        let fontSize = setup.fontSize ?? body.fontSize
        let lineH = setup.lineHeight ?? body.lineHeight
        let textProfile = setup.textLayoutProfile
        let left = 0.0
        let colW = measureWidth
        let hyphenOpts: EnglishHyphenator.Options = {
            guard setup.hyphenationEnabled, textProfile != .jlreq else { return .off }
            if ProcessInfo.processInfo.environment["BUNCHOU_HYPHENATION"] == "0" { return .off }
            return EnglishHyphenator.Options(enabled: true)
        }()
        let mathMeasurer = fonts?.measurer(.math)
        let fallbackMath = mathMeasurer == nil ? FontLocator.defaultSet()?.face(.math) : nil
        let constants = try MathTableLoader.load(
            fontPath: mathMeasurer?.path ?? fallbackMath?.path ?? "",
            faceIndex: mathMeasurer?.faceIndex ?? fallbackMath?.faceIndex ?? 0
        )

        var y = measureWidth
        var glyphs: [PlacedGlyph] = []
        var rules: [PlacedRule] = []
        var fills: [PlacedFill] = []
        var images: [PlacedImage] = []
        var figNo = 0
        var tblNo = 0
        var algNo = 0
        var thmNo = 0
        let secNo = 0

        func ensure(_ h: Double) { y -= h }

        for block in blocks {
            switch block {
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
                y -= box.height + 6
                let indent: Double = {
                    switch bundle.displayMathRules.placement {
                    case .indentOneEm: return fontSize
                    case .center: return max(0, (colW - box.width) / 2)
                    }
                }()
                Typesetter.paintMath(box, x: left + indent, y: y, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                let num = "(\(eqNo))"
                Typesetter.place(num, x: left + colW - Typesetter.width(of: num, size: fontSize, measurer: measurer), y: y, size: fontSize, measurer: measurer, role: .latinRoman, into: &glyphs)
                y -= box.depth + 8
            case .table(let table):
                tblNo += 1
                let tableGeo = TableLayout.prepareGeometry(table: table, width: colW, lineH: lineH, fontSize: fontSize, padEm: bundle.tableCellPadEm, measurer: measurer, fonts: fonts, constants: constants)
                _ = FigureMeasure.tableBox(table: table, geometry: tableGeo, span: false)
                if bundle.floats.tableCaption == .above {
                    placeCaption(
                        caption: table.caption, prefix: "表\(tblNo)　", bundle: bundle,
                        left: left, colW: colW, lineH: lineH, y: &y,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                    )
                    y -= 8
                }
                TableLayout.place(
                    table: table, geometry: tableGeo, x: left, yTop: &y, lineH: lineH, measurer: measurer,
                    glyphs: &glyphs, rules: &rules, fills: &fills,
                    rows: 0..<tableGeo.rowPlans.count, repeatHeaderFrom: nil, headerRows: 0
                )
                if bundle.floats.tableCaption == .below {
                    placeCaption(
                        caption: table.caption, prefix: "表\(tblNo)　", bundle: bundle,
                        left: left, colW: colW, lineH: lineH, y: &y,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                    )
                }
                y -= 6
            case .figure(let fig):
                figNo += 1
                let box: LayoutBox
                if let picture = fig.pictureSource, !picture.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let pic = try PictureParse.parsePictureSource(picture)
                    let program = PictureLower.lower(pic)
                    let math = PicturePaint.mathBox(from: program)
                    box = FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: colW)
                } else if let uml = fig.umlSource, !uml.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let math = try DiagramPaint.mathBox(uml: uml)
                    box = FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: colW)
                } else if let mermaid = fig.mermaidSource, !mermaid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let math = try DiagramPaint.mathBox(mermaid: mermaid)
                    box = FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: colW)
                } else if let diagram = fig.diagramSource, !diagram.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let fonts {
                    let figPol = manuscript.notesPolicy.figure
                    let env = figPol.diagramEnvironment
                    let wrapped = "\\begin{\(env)}\n\(diagram)\n\\end{\(env)}"
                    let src = diagram.contains("\\begin{\(env)}") ? diagram : (figPol.wrapBareSource ? wrapped : diagram)
                    let math = MathLayout.box(src, style: .display, size: fontSize, fonts: fonts, constants: constants)
                    box = FigureMeasure.drawingBox(math: math, figure: fig, columnWidth: colW, textWidth: colW)
                } else {
                    box = try FigureMeasure.rasterBox(figure: fig, columnWidth: colW, textWidth: colW)
                }
                if bundle.floats.figureCaption == .above {
                    placeCaption(
                        caption: fig.caption, prefix: "図\(figNo)　", bundle: bundle,
                        left: left, colW: colW, lineH: lineH, y: &y,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                    )
                }
                switch box.content {
                case .drawing(let math, let scale):
                    y -= box.height + 6
                    Typesetter.paintMath(math, x: left + max(0, (colW - box.width) / 2), y: y, scale: scale, fonts: fonts, into: &glyphs, rules: &rules, fills: &fills)
                    y -= box.depth + 8
                case .raster(let path):
                    y -= box.height
                    images.append(PlacedImage(path: path, x: left + max(0, (colW - box.width) / 2), y: y, width: box.width, height: box.height, pdf: ImageMetrics.isPDF(path)))
                    y -= 8
                case .table:
                    break
                }
                if bundle.floats.figureCaption == .below {
                    placeCaption(
                        caption: fig.caption, prefix: "図\(figNo)　", bundle: bundle,
                        left: left, colW: colW, lineH: lineH, y: &y,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                    )
                }
            case .list(let list):
                let listCursor = ListBaselineCursor(y)
                ListLayout.paint(
                    list, left: left, colW: colW, cursor: listCursor, advanceLine: {
                        ensure(lineH)
                        listCursor.y -= lineH
                        y = listCursor.y
                    },
                    fontSize: fontSize, lineH: lineH, textProfile: textProfile, language: manuscript.setup.language,
                    hyphen: hyphenOpts, fonts: fonts, constants: constants, measurer: measurer,
                    glyphs: &glyphs, rules: &rules, fills: &fills
                )
                y = listCursor.y - 4
            case .references(let refs):
                ensure(lineH * 2)
                y -= lineH
                Typesetter.place("参考文献", x: left, y: y, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                for (idx, ref) in refs.enumerated() {
                    let label = bundle.referenceListRules.prefix(for: idx + 1)
                    let items = Typesetter.buildItems(ref, size: body.referenceSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                    let solved = Breaker.solve(items, lineWidth: colW - fontSize * 2)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                    for (bi, br) in breaks.enumerated() {
                        ensure(lineH)
                        y -= lineH
                        if bi == 0 {
                            Typesetter.place(label, x: left, y: y, size: body.referenceSize, measurer: measurer, into: &glyphs)
                        }
                        Typesetter.placeLine(items, br, x: left + fontSize * 2, y: y, width: colW - fontSize * 2, size: body.referenceSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                    }
                }
            case .theorem(let kind, let bodyInlines, _):
                if kind != .proof { thmNo += 1 }
                let head = kind == .proof ? "証明　" : bundle.theoremRules.runningLabel(kind: kind, section: secNo, index: thmNo)
                var inlines: [Inline] = [.text(head)]
                inlines.append(contentsOf: bodyInlines)
                if kind == .proof { inlines.append(.text(" □")) }
                let items = Typesetter.buildItems(inlines, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphenOpts)
                let solved = Breaker.solve(items, lineWidth: colW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                for br in breaks {
                    ensure(lineH)
                    y -= lineH
                    Typesetter.placeLine(items, br, x: left, y: y, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                }
            case .listing(let listing):
                if !listing.caption.japanese.isEmpty || !listing.caption.english.isEmpty {
                    placeCaption(
                        caption: listing.caption, prefix: "", bundle: bundle,
                        left: left, colW: colW, lineH: lineH, y: &y,
                        glyphs: &glyphs, rules: &rules, fills: &fills,
                        measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                    )
                }
                let mono = fontSize * 0.85
                let lh = mono * 1.35
                for line in listing.lines {
                    ensure(lh)
                    y -= lh
                    var x = left
                    for ch in line.unicodeScalars {
                        let adv = fonts?.advance(of: ch, size: mono, role: .mono) ?? measurer.advance(of: ch, size: mono)
                        glyphs.append(PlacedGlyph(text: String(ch), x: x, y: y, size: mono, ruby: false, role: .mono))
                        x += adv
                    }
                }
            case .algorithm(let alg):
                algNo += 1
                placeCaption(
                    caption: alg.caption, prefix: "Alg. \(algNo)　", bundle: bundle,
                    left: left, colW: colW, lineH: lineH, y: &y,
                    glyphs: &glyphs, rules: &rules, fills: &fills,
                    measurer: measurer, fonts: fonts, constants: constants, textProfile: textProfile, hyphen: hyphenOpts
                )
                let size = fontSize * 0.9
                for (n, line) in alg.lines.enumerated() {
                    ensure(lineH)
                    y -= lineH
                    Typesetter.place("\(n + 1): \(line)", x: left, y: y, size: size, measurer: measurer, role: .latinRoman, into: &glyphs)
                }
            case .acknowledgment(let paras):
                ensure(lineH * 2)
                Typesetter.place("謝辞", x: left, y: y, size: body.fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
                for para in paras {
                    let items = Typesetter.buildItems(para, size: fontSize, measurer: measurer, fonts: fonts, constants: constants, indent: true, textProfile: textProfile, hyphen: hyphenOpts)
                    let solved = Breaker.solve(items, lineWidth: colW)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                    for br in breaks {
                        ensure(lineH)
                        y -= lineH
                        Typesetter.placeLine(items, br, x: left, y: y, width: colW, size: fontSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                    }
                }
            case .appendix:
                ensure(lineH * 2)
                Typesetter.place("付録", x: left, y: y, size: fontSize, measurer: measurer, role: .jpSans, into: &glyphs)
            case .heading, .paragraph, .columnBreak:
                break
            }
        }

        let box = EmbeddedHorizontalLayout.bboxForExport(glyphs: glyphs, rules: rules, fills: fills, images: images)
        return EmbeddedHorizontalLayout.Fragment(
            width: max(box.width, 1),
            height: box.height,
            glyphs: glyphs,
            rules: rules,
            fills: fills,
            images: images
        )
    }

    private static func placeCaption(
        caption: Caption,
        prefix: String,
        bundle: StyleBundle,
        left: Double,
        colW: Double,
        lineH: Double,
        y: inout Double,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill],
        measurer: TextMeasuring,
        fonts: FontSetMeasurer?,
        constants: MathConstants,
        textProfile: TextLayoutProfile,
        hyphen: EnglishHyphenator.Options
    ) {
        let size = bundle.body.captionSize
        if !caption.japanese.isEmpty || !prefix.isEmpty {
            y -= lineH
            Typesetter.place(prefix, x: left, y: y, size: size, measurer: measurer, role: .jpSans, into: &glyphs)
            let items = Typesetter.buildItems(caption.japanese, size: size, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphen)
            let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
            Typesetter.placeLine(items, br, x: left + Typesetter.width(of: prefix, size: size, measurer: measurer), y: y, width: colW, size: size, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
        }
        if !caption.english.isEmpty {
            y -= lineH
            let enPrefix = prefix.replacingOccurrences(of: "図", with: "Fig. ").replacingOccurrences(of: "表", with: "Table ")
            Typesetter.place(enPrefix, x: left, y: y, size: size * 0.95, measurer: measurer, role: .latinItalic, into: &glyphs)
            let items = Typesetter.buildItems(caption.english, size: size * 0.95, measurer: measurer, fonts: fonts, constants: constants, indent: false, textProfile: textProfile, hyphen: hyphen)
            let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
            Typesetter.placeLine(items, br, x: left + Typesetter.width(of: enPrefix, size: size * 0.95, measurer: measurer), y: y, width: colW, size: size * 0.95, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
        }
    }
}