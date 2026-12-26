public struct PlacedGlyph: Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var size: Double
    public var ruby: Bool
    public var invisible: Bool = false
}

public struct PlacedImage: Sendable {
    public var path: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
}

public struct PlacedRule: Sendable {
    public var x1: Double
    public var y: Double
    public var x2: Double
}

public struct PlacedPage: Sendable {
    public var glyphs: [PlacedGlyph]
    public var rules: [PlacedRule]
    public var images: [PlacedImage] = []
}

public struct LayoutResult: Sendable {
    public var pages: [PlacedPage]
    public var pageWidth: Double
    public var pageHeight: Double
    public var columns: Int
    public var decisionsIndependentOfPDF: Bool = true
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

    public static func layout(_ ms: Manuscript, measurer: TextMeasuring, options: LayoutOptions = LayoutOptions()) -> LayoutResult {
        var setup = ms.setup
        if let v = options.paper { setup.paper = v }
        if let v = options.columns { setup.columns = v }
        if let v = options.marginTopMM { setup.marginTopMM = v }
        if let v = options.marginBottomMM { setup.marginBottomMM = v }
        if let v = options.marginLeftMM { setup.marginLeftMM = v }
        if let v = options.marginRightMM { setup.marginRightMM = v }
        if let v = options.columnGapMM { setup.columnGapMM = v }

        let pageW = 595.28
        let pageH = 841.89
        let left = setup.marginLeftMM * mm
        let right = pageW - setup.marginRightMM * mm
        let top = pageH - setup.marginTopMM * mm
        let bottom = setup.marginBottomMM * mm
        let cols = max(1, setup.columns)
        let gap = setup.columnGapMM * mm
        let colW = (right - left - gap * Double(cols - 1)) / Double(cols)
        let fontSize = options.fontSize
        let lineH = options.lineHeight

        var pages: [PlacedPage] = []
        var glyphs: [PlacedGlyph] = []
        var rules: [PlacedRule] = []
        var images: [PlacedImage] = []

        func flushPage() {
            pages.append(PlacedPage(glyphs: glyphs, rules: rules, images: images))
            glyphs = []
            rules = []
            images = []
        }

        var y = top
        // 表題部。見本どおり表題は中央、氏名と所属は横並び、所属記号は上付き。
        if let t = ms.title.title {
            let size = options.titleSize
            let w = width(of: t, size: size, measurer: measurer)
            let x = left + max(0, (right - left - w) / 2)
            y -= size
            place(t, x: x, y: y, size: size, measurer: measurer, into: &glyphs)
            y -= 10
        }
        if !ms.title.authors.isEmpty {
            y -= options.authorSize + 4
            placeAuthorRow(ms.title.authors, y: y, size: options.authorSize, markSize: options.markSize, left: left, right: right, measurer: measurer, into: &glyphs)
        }
        if !ms.title.affiliations.isEmpty {
            y -= options.authorSize + 4
            placeAuthorRow(ms.title.affiliations, y: y, size: options.authorSize, markSize: options.markSize, left: left, right: right, measurer: measurer, into: &glyphs)
        }
        if ms.title.title != nil || !ms.title.authors.isEmpty {
            // 見本の本文開始 ≈71.22mm に合わせ、表題部のあとを空ける
            y -= 55
        }

        let bodyTop = y
        var col = 0
        var colY = bodyTop
        let noteReserve: Double = {
            var h = 0.0
            if ms.title.englishTitle != nil || !ms.title.englishAuthors.isEmpty {
                h += 10 + Double(1 + ms.title.englishAuthors.count) * 12
            }
            h += Double(ms.footnotes.count) * 12
            return h
        }()

        func colLeft(_ c: Int) -> Double { left + Double(c) * (colW + gap) }
        func colBottom() -> Double { bottom + noteReserve + 8 }

        func newColumn() {
            col += 1
            if col >= cols {
                flushPage()
                col = 0
                colY = top
            } else {
                colY = pages.isEmpty && ms.title.title != nil ? bodyTop : top
                if pages.isEmpty { colY = bodyTop }
            }
        }

        func ensure(_ h: Double) {
            if colY - h < colBottom() { newColumn() }
        }

        for block in ms.blocks {
            switch block {
            case .heading(let text):
                let need = lineH * 2
                if colY - need < colBottom() + lineH { newColumn() }
                ensure(lineH * 2)
                colY -= lineH
                place(text, x: colLeft(col), y: colY, size: fontSize, measurer: measurer, into: &glyphs)
                colY -= lineH * 0.4
            case .paragraph(let inlines):
                let items = buildItems(inlines, size: fontSize, measurer: measurer, indent: true)
                let solved = Breaker.solve(items, lineWidth: colW)
                let breaks = solved?.breaks ?? [LineBreak(start: 0, end: items.count - 1, ratio: 0, demerits: 0)]
                for br in breaks {
                    ensure(lineH)
                    colY -= lineH
                    placeLine(items, br, x: colLeft(col), y: colY, width: colW, size: fontSize, measurer: measurer, into: &glyphs)
                }
                colY -= 2
            case .columnBreak:
                newColumn()
            case .figure(let path, let caption):
                let px = ImageMetrics.pixels(of: path)
                let aspect = px.map { Double($0.height) / Double($0.width) } ?? 0.5
                var figW = colW
                var figH = colW * aspect
                let capH = caption.isEmpty ? 0.0 : lineH
                if colY - (figH + capH + 8) < colBottom() { newColumn() }
                ensure(min(figH + capH + 8, colY - colBottom()))
                let room = max(colY - colBottom() - capH - 8, lineH)
                if figH > room {
                    figH = room
                    figW = aspect > 0 ? figH / aspect : colW
                }
                colY -= figH
                let figX = colLeft(col) + max(0, (colW - figW) / 2)
                images.append(PlacedImage(path: path, x: figX, y: colY, width: figW, height: figH))
                if !caption.isEmpty {
                    colY -= lineH
                    let items = buildItems(caption, size: fontSize * 0.9, measurer: measurer, indent: false)
                    let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                    placeLine(items, br, x: colLeft(col), y: colY, width: colW, size: fontSize * 0.9, measurer: measurer, into: &glyphs)
                }
                colY -= 8
            case .displayMath(let src):
                ensure(lineH * 1.4)
                colY -= lineH * 1.4
                let runs = MathRender.runs(src)
                var w = 0.0
                for run in runs {
                    w += width(of: run.text, size: fontSize * run.size, measurer: measurer)
                }
                var x = colLeft(col) + max(0, (colW - w) / 2)
                for run in runs {
                    let rs = fontSize * run.size
                    var cx = x
                    for s in run.text.unicodeScalars {
                        glyphs.append(PlacedGlyph(text: String(s), x: cx, y: colY + run.rise * fontSize, size: rs, ruby: false))
                        cx += measurer.advance(of: s, size: rs)
                    }
                    x = cx
                }
                colY -= 4
            case .references(let refs):
                ensure(lineH * 2)
                colY -= lineH
                place("参考文献", x: colLeft(col), y: colY, size: fontSize, measurer: measurer, into: &glyphs)
                colY -= 4
                for (idx, ref) in refs.enumerated() {
                    let label = "\(idx + 1). "
                    let items = buildItems(ref, size: fontSize * 0.9, measurer: measurer, indent: false)
                    let solved = Breaker.solve(items, lineWidth: colW - fontSize * 2)
                    let breaks = solved?.breaks ?? [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
                    for (bi, br) in breaks.enumerated() {
                        ensure(lineH)
                        colY -= lineH
                        if bi == 0 {
                            place(label, x: colLeft(col), y: colY, size: fontSize * 0.9, measurer: measurer, into: &glyphs)
                        }
                        placeLine(items, br, x: colLeft(col) + fontSize * 2, y: colY, width: colW - fontSize * 2, size: fontSize * 0.9, measurer: measurer, into: &glyphs)
                    }
                }
                colY -= 6
            case .table(let rows):
                let rowH = lineH
                let tableH = Double(rows.count) * rowH + 4
                if colY - tableH < colBottom() { newColumn() }
                ensure(tableH)
                let colCount = rows.map(\.count).max() ?? 1
                let cellW = colW / Double(max(colCount, 1))
                for row in rows {
                    colY -= rowH
                    for (ci, cell) in row.enumerated() {
                        let items = buildItems(cell, size: fontSize * 0.95, measurer: measurer, indent: false)
                        let br = LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)
                        placeLine(items, br, x: colLeft(col) + Double(ci) * cellW, y: colY, width: cellW, size: fontSize * 0.95, measurer: measurer, into: &glyphs)
                    }
                    rules.append(PlacedRule(x1: colLeft(col), y: colY - 2, x2: colLeft(col) + colW))
                }
                colY -= 6
            }
        }

        // 脚注と英文脚注はページ下部。学会見本では英文は左段下。
        let noteY = bottom + 4
        if let et = ms.title.englishTitle {
            let ruleY = noteY + Double(ms.title.englishAuthors.count + 1) * 12 + 6
            rules.append(PlacedRule(x1: left, y: ruleY, x2: left + colW * 0.85))
            var ny = ruleY - 12
            place(et, x: left + 3.9 * mm, y: ny, size: options.noteSize, measurer: measurer, into: &glyphs)
            for ea in ms.title.englishAuthors {
                ny -= 12
                place(ea, x: left + 3.9 * mm, y: ny, size: options.noteSize, measurer: measurer, into: &glyphs)
            }
        }
        if !ms.footnotes.isEmpty {
            var ny = (ms.title.englishTitle == nil ? bottom + 8 : bottom + 8)
            if ms.title.englishTitle != nil {
                ny = bottom + Double(ms.title.englishAuthors.count + 2) * 12 + 10
            }
            for fn in ms.footnotes.reversed() {
                let text = inlinesPlain(fn.inlines)
                place("\(fn.id) \(text)", x: colLeft(0), y: ny, size: options.noteSize, measurer: measurer, into: &glyphs)
                ny += 12
            }
        }

        flushPage()
        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [])) }
        return LayoutResult(pages: pages, pageWidth: pageW, pageHeight: pageH, columns: cols)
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
        for (i, item) in items.enumerated() {
            let (n, m) = splitMark(item)
            place(n, x: x, y: y, size: size, measurer: measurer, into: &glyphs)
            x += width(of: n, size: size, measurer: measurer)
            if let m {
                place(m, x: x, y: y + size * 0.35, size: markSize, measurer: measurer, into: &glyphs)
                x += markSize
            }
            x += size
            _ = i
        }
    }

    static func width(of text: String, size: Double, measurer: TextMeasuring) -> Double {
        text.unicodeScalars.reduce(0) { $0 + measurer.advance(of: $1, size: size) }
    }

    static func place(_ text: String, x: Double, y: Double, size: Double, measurer: TextMeasuring, into glyphs: inout [PlacedGlyph]) {
        var cx = x
        for s in text.unicodeScalars {
            glyphs.append(PlacedGlyph(text: String(s), x: cx, y: y, size: size, ruby: false))
            cx += measurer.advance(of: s, size: size)
        }
    }

    static func inlinesPlain(_ inlines: [Inline]) -> String {
        inlines.map {
            switch $0 {
            case .text(let t): return t
            case .ruby(let b, let r, _): return b + "《" + r.replacingOccurrences(of: "|", with: "") + "》"
            case .kenten(let t): return t
            case .noteMark(let id): return id
            case .math(let s): return MathRender.linear(s)
            case .citation(let id): return "[" + id + "]"
            }
        }.joined()
    }

    public static func buildItems(_ inlines: [Inline], size: Double, measurer: TextMeasuring, indent: Bool) -> [BoxItem] {
        var items: [BoxItem] = []
        if indent {
            items.append(BoxItem(kind: .box, width: size, glyph: GlyphRun(text: "", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)))
        }
        var prevClass: CharClass? = nil
        func addScalar(_ s: Unicode.Scalar, ruby: String?, kenten: Bool, note: Bool, rubySize: Double, rubySpan: Int = 1, glyphSize: Double? = nil, rise: Double = 0) {
            let cls = Classes.classify(s)
            let drawSize = glyphSize ?? size
            if let p = prevClass, let g = Spacing.glue(p, cls) {
                items.append(BoxItem(kind: .glue, width: g.width * size, stretch: g.stretch * size, shrink: g.shrink * size))
            }
            let em = Classes.boxEm(cls) ?? (measurer.advance(of: s, size: drawSize) / drawSize)
            let w = em * drawSize
            items.append(BoxItem(kind: .box, width: w, glyph: GlyphRun(text: String(s), size: drawSize, offsetEm: Classes.glyphOffsetEm(cls), ruby: ruby, rubySize: rubySize, rubySpan: rubySpan, kenten: kenten, note: note, rise: rise)))
            if let p = prevClass {
                var pen = Spacing.breakPenalty(prev: p, next: cls, nextScalar: s)
                // 欧文の単語の途中では行を分けない。空きとハイフンのあとだけ分ける。
                if p == .western && cls == .western && s != "-" && s != "‐" {
                    pen = max(pen, 10000)
                }
                if cls == .western && (s == "." || s == "," || s == ";" || s == ":") {
                    pen = max(pen, 10000)
                }
                if pen > 0 {
                    items.append(BoxItem(kind: .penalty, penalty: pen))
                } else if cls == .space || s == "-" || s == "‐" || Classes.isWaji(cls) {
                    items.append(BoxItem(kind: .penalty, penalty: 0))
                }
            }
            prevClass = cls
        }

        // ルビが親文字より長いときは、JIS X 4051 の 1:2:1 で親文字の前後と字間を空ける。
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
            let unit = extra / Double(2 * baseCount)
            items[boxIdx[0]].width += unit
            if var g = items[boxIdx[0]].glyph {
                g.offsetEm += unit / size
                items[boxIdx[0]].glyph = g
            }
            items[boxIdx[baseCount - 1]].width += unit
            if baseCount > 1 {
                for k in stride(from: baseCount - 2, through: 0, by: -1) {
                    items.insert(BoxItem(kind: .glue, width: 2 * unit, stretch: 0, shrink: 0), at: boxIdx[k] + 1)
                }
            }
        }

        for inline in inlines {
            switch inline {
            case .text(let t):
                let scalars = Array(t.unicodeScalars)
                for (i, s) in scalars.enumerated() {
                    addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0)
                    // 合印の前では行を分けない: 次が note のときは処理しない
                    _ = i
                }
            case .ruby(let base, let ruby, let kind):
                let rubySize = size / 2
                switch kind {
                case .mono:
                    for s in base.unicodeScalars {
                        addScalar(s, ruby: ruby, kenten: false, note: false, rubySize: rubySize, rubySpan: 1)
                        widenIfRubyLonger(ruby, rubySize: rubySize, baseCount: 1)
                    }
                case .group:
                    // 一体。途中の改行ペナルティを置かない。ルビは先頭の親文字に一度だけ載せる。
                    let scalars = Array(base.unicodeScalars)
                    for (i, s) in scalars.enumerated() {
                        addScalar(s, ruby: i == 0 ? ruby : nil, kenten: false, note: false, rubySize: rubySize, rubySpan: i == 0 ? scalars.count : 0)
                        if i + 1 < scalars.count {
                            items.append(BoxItem(kind: .penalty, penalty: 10000))
                        }
                    }
                    widenIfRubyLonger(ruby, rubySize: rubySize, baseCount: scalars.count)
                case .jukugo:
                    let parts = ruby.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                    let bases = Array(base)
                    let longRuby = parts.contains { $0.unicodeScalars.count >= 3 }
                    if longRuby {
                        // JLREQ: どれかのルビが3字以上なら、熟語全体にグループルビとして載せる
                        let joined = parts.joined()
                        let scalars = Array(base.unicodeScalars)
                        for (i, s) in scalars.enumerated() {
                            addScalar(s, ruby: i == 0 ? joined : nil, kenten: false, note: false, rubySize: rubySize, rubySpan: i == 0 ? scalars.count : 0)
                            if i + 1 < scalars.count {
                                items.append(BoxItem(kind: .penalty, penalty: 10000))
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
                // 合印の前では行を分けない
                items.append(BoxItem(kind: .penalty, penalty: 10000))
                for s in id.unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
                }
            case .math(let src):
                for run in MathRender.runs(src) {
                    for s in run.text.unicodeScalars {
                        addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0, glyphSize: run.size * size, rise: run.rise * size)
                    }
                }
            case .citation(let id):
                items.append(BoxItem(kind: .penalty, penalty: 10000))
                for s in ("[" + id + "]").unicodeScalars {
                    addScalar(s, ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
                }
            }
        }
        items.append(BoxItem(kind: .glue, width: 0, stretch: 10000, shrink: 0))
        items.append(BoxItem(kind: .penalty, penalty: -Breaker.infinity))
        return items
    }

    static func placeLine(_ items: [BoxItem], _ br: LineBreak, x: Double, y: Double, width: Double, size: Double, measurer: TextMeasuring, into glyphs: inout [PlacedGlyph]) {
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
        if natural < width, stretch > 0 { ratio = (width - natural) / stretch }
        if natural > width, shrink > 0 { ratio = (width - natural) / shrink }
        var cx = x
        for i in br.start...end {
            let it = items[i]
            if it.kind == .glue {
                var g = it.width
                if ratio >= 0 { g += ratio * it.stretch } else { g += ratio * it.shrink }
                cx += g
            } else if it.kind == .box, let g = it.glyph, !g.text.isEmpty {
                let gx = cx + g.offsetEm * size
                if g.note {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx, y: y + size * 0.35, size: size * 0.6, ruby: false))
                } else {
                    glyphs.append(PlacedGlyph(text: g.text, x: gx, y: y + g.rise, size: g.size, ruby: false))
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
                    // コピー文字列にルビを含める。見た目は上のルビ、抽出用に親文字の直後へ置く。
                    var ix = cx + it.width
                    let step = 0.2
                    glyphs.append(PlacedGlyph(text: "《", x: ix, y: y, size: size * 0.01, ruby: true, invisible: true))
                    ix += step
                    for rs in ruby.unicodeScalars where String(rs) != "|" {
                        glyphs.append(PlacedGlyph(text: String(rs), x: ix, y: y, size: size * 0.01, ruby: true, invisible: true))
                        ix += step
                    }
                    glyphs.append(PlacedGlyph(text: "》", x: ix, y: y, size: size * 0.01, ruby: true, invisible: true))
                }
                if g.kenten {
                    glyphs.append(PlacedGlyph(text: "•", x: cx + it.width / 2 - size * 0.15, y: y + size * 0.95, size: size / 2, ruby: true))
                }
                cx += it.width
            }
        }
    }
}

enum MathRender {
    struct Run {
        var text: String
        var size: Double
        var rise: Double
    }

    static func linear(_ src: String) -> String {
        runs(src).map(\.text).joined()
    }

    static func runs(_ src: String) -> [Run] {
        var s = src
        let map: [(String, String)] = [
            ("\\alpha", "α"), ("\\beta", "β"), ("\\gamma", "γ"),
            ("\\times", "×"), ("\\cdot", "⋅"), ("\\leq", "≤"), ("\\geq", "≥"),
            ("\\sum", "Σ"), ("\\int", "∫"),
        ]
        for (a, b) in map { s = s.replacingOccurrences(of: a, with: b) }
        var out: [Run] = []
        var buf = ""
        let chars = Array(s)
        var i = 0
        func flush() {
            if !buf.isEmpty { out.append(Run(text: buf, size: 1, rise: 0)); buf = "" }
        }
        while i < chars.count {
            if chars[i] == "^" || chars[i] == "_" {
                flush()
                let superFlag = chars[i] == "^"
                i += 1
                var piece = ""
                if i < chars.count, chars[i] == "{" {
                    i += 1
                    while i < chars.count, chars[i] != "}" { piece.append(chars[i]); i += 1 }
                    if i < chars.count { i += 1 }
                } else if i < chars.count {
                    piece.append(chars[i]); i += 1
                }
                out.append(Run(text: piece, size: 0.7, rise: superFlag ? 0.45 : -0.2))
                continue
            }
            buf.append(chars[i])
            i += 1
        }
        flush()
        return out
    }
}
