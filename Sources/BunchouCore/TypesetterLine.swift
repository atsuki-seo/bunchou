import Foundation

extension Typesetter {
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
        hyphen: EnglishHyphenator.Options = .off,
        vertical: Bool = false
    ) -> [BoxItem] {
        var items: [BoxItem] = []
        if indent {
            items.append(BoxItem(kind: .box, width: size, glyph: GlyphRun(text: "", size: size, offsetEm: 0, ruby: nil, rubySize: 0, rubySpan: 0, kenten: false, note: false, rise: 0)))
        }
        var prevClass: CharClass? = nil
        var prevScalar: Unicode.Scalar? = nil
        var prevPrevScalar: Unicode.Scalar? = nil
        func addScalar(_ s: Unicode.Scalar, ruby: String?, kenten: Bool, note: Bool, rubySize: Double, rubySpan: Int = 1, glyphSize: Double? = nil, rise: Double = 0, next: Unicode.Scalar? = nil) {
            let cls = Classes.classify(s, japanese: textProfile != .western, prev: prevScalar, next: next)
            let drawSize = glyphSize ?? size
            var startPen = 0.0
            let charMode = TextLayoutProfileResolution.layoutMode(for: cls, profile: textProfile)
            if prevClass != nil, charMode == .jlreq {
                if Spacing.forbidsLineStart(cls) || s == "ー" || s == "々" {
                    startPen = Breaker.infinity
                }
                if let p = prevClass, Spacing.inseparables(p, cls) {
                    startPen = max(startPen, Breaker.infinity)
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
            if let p = prevClass, var g = Spacing.glue(p, cls) {
                if vertical, Spacing.verticalSolidException(prevPrev: prevPrevScalar, prev: prevScalar, current: s, next: next) {
                    g.width = 0
                    g.stretch = 0
                    g.shrink = 0
                }
                items.append(BoxItem(kind: .glue, width: g.width * size, stretch: g.stretch * size, shrink: g.shrink * size))
            }
            let role: FontRole = Classes.usesJapaneseFont(s) && Classes.isWaji(cls) ? .jpSerif : .latinRoman
            let westernSpace = (textProfile == .western || textProfile == .mixed)
                && (cls == .space || cls == .westernSpace)
                && ProcessInfo.processInfo.environment["BUNCHOU_INTERWORD_GLUE"] != "0"
            if westernSpace {
                var spaceGlyph = GlyphRun(text: " ", size: drawSize, offsetEm: 0, ruby: ruby, rubySize: rubySize, rubySpan: rubySpan, kenten: kenten, note: note, rise: rise)
                spaceGlyph.role = role
                items.append(BoxItem(
                    kind: .glue,
                    width: 0.333 * drawSize,
                    stretch: 0.167 * drawSize,
                    shrink: 0.111 * drawSize,
                    glyph: spaceGlyph
                ))
            } else {
            let adv: Double
            if let fonts {
                adv = fonts.advance(of: s, size: drawSize, role: role)
            } else {
                adv = measurer.advance(of: s, size: drawSize)
            }
            let em = Classes.boxEm(cls, scalar: s) ?? (adv / drawSize)
            let w = em * drawSize
            var glyph = GlyphRun(text: String(s), size: drawSize, offsetEm: Classes.glyphOffsetEm(cls), ruby: ruby, rubySize: rubySize, rubySpan: rubySpan, kenten: kenten, note: note, rise: rise)
            glyph.role = role
            items.append(BoxItem(kind: .box, width: w, glyph: glyph))
            }
            if charMode == .jlreq, Spacing.forbidsLineEnd(cls) {
                items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
            } else if let p = prevClass {
                var pen = 0.0
                if westernWordContinues(prev: p, next: cls, scalar: s) {
                    pen = max(pen, Breaker.infinity)
                }
                if pen > 0 {
                    items.append(BoxItem(kind: .penalty, penalty: pen))
                } else if startPen == 0 && (cls == .space || cls == .westernSpace || s == "-" || s == "‐" || Classes.isWaji(cls)) {
                    items.append(BoxItem(kind: .penalty, penalty: 0))
                }
            }
            prevClass = cls
            prevPrevScalar = prevScalar
            prevScalar = s
        }

        func addScalars(_ scalars: [Unicode.Scalar], ruby: String?, kenten: Bool, note: Bool, rubySize: Double) {
            for (i, s) in scalars.enumerated() {
                let next = i + 1 < scalars.count ? scalars[i + 1] : nil
                addScalar(s, ruby: ruby, kenten: kenten, note: note, rubySize: rubySize, next: next)
            }
        }

        func emitWesternWord(_ word: String) {
            let breaks = hyphen.enabled ? Set(EnglishHyphenator.breakIndices(in: word, options: hyphen)) : []
            let scalars = Array(word.unicodeScalars)
            var charIndex = 0
            for (i, s) in scalars.enumerated() {
                let next = i + 1 < scalars.count ? scalars[i + 1] : nil
                addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0, next: next)
                charIndex += 1
                if breaks.contains(charIndex) {
                    let hyphenW: Double
                    if let fonts {
                        hyphenW = fonts.advance(of: "-", size: size, role: .latinRoman)
                    } else {
                        hyphenW = measurer.advance(of: "-", size: size)
                    }
                    items.append(BoxItem(kind: .penalty, width: hyphenW, penalty: 50, flagged: true))
                }
            }
        }

        func emitText(_ t: String) {
            let scalars = Array(t.unicodeScalars)
            let useWesternWords = textProfile == .western || textProfile == .mixed
            guard useWesternWords else {
                addScalars(scalars, ruby: nil, kenten: false, note: false, rubySize: 0)
                return
            }
            var i = 0
            while i < scalars.count {
                let s = scalars[i]
                let prev = i > 0 ? scalars[i - 1] : prevScalar
                let next = i + 1 < scalars.count ? scalars[i + 1] : nil
                let cls = Classes.classify(s, japanese: textProfile != .western, prev: prev, next: next)
                if cls == .western, s != "-", s != "‐" {
                    var j = i
                    while j < scalars.count {
                        let sj = scalars[j]
                        let p = j > 0 ? scalars[j - 1] : prevScalar
                        let n = j + 1 < scalars.count ? scalars[j + 1] : nil
                        if Classes.classify(sj, japanese: textProfile != .western, prev: p, next: n) == .western, sj != "-", sj != "‐" {
                            j += 1
                        } else {
                            break
                        }
                    }
                    emitWesternWord(String(String.UnicodeScalarView(scalars[i ..< j])))
                    i = j
                } else {
                    addScalar(s, ruby: nil, kenten: false, note: false, rubySize: 0, next: next)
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
                    var insertAt = boxIdx[k] + 1
                    if insertAt < items.count, items[insertAt].kind == .penalty {
                        insertAt += 1
                    }
                    items.insert(BoxItem(kind: .glue, width: innerShare, stretch: 0, shrink: 0), at: insertAt)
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
                    let groupStart = items.count
                    for (i, s) in scalars.enumerated() {
                        addScalar(s, ruby: i == 0 ? ruby : nil, kenten: false, note: false, rubySize: rubySize, rubySpan: i == 0 ? scalars.count : 0)
                        if i + 1 < scalars.count {
                            if let last = items.last, last.kind == .penalty, last.penalty < Breaker.infinity {
                                items.removeLast()
                            }
                            items.append(BoxItem(kind: .penalty, penalty: Breaker.infinity))
                        }
                    }
                    for i in groupStart..<items.count where items[i].kind == .glue {
                        items[i].stretch = 0
                        items[i].shrink = 0
                    }
                    widenIfRubyLonger(ruby, rubySize: rubySize, baseCount: scalars.count)
                case .jukugo:
                    let parts = ruby.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                    let bases = Array(base)
                    for (i, ch) in bases.enumerated() {
                        let r = i < parts.count ? parts[i] : ""
                        addScalar(ch.unicodeScalars.first!, ruby: r, kenten: false, note: false, rubySize: rubySize, rubySpan: 1)
                        widenIfRubyLonger(r, rubySize: rubySize, baseCount: 1)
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
                addScalars(Array(("[" + id + "]").unicodeScalars), ruby: nil, kenten: false, note: true, rubySize: size * 0.6)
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
                if let glyph = it.glyph, !glyph.text.isEmpty {
                    glyphs.append(PlacedGlyph(text: glyph.text, x: cx, y: y + glyph.rise, size: glyph.size, ruby: false, role: glyph.role))
                }
                cx += g
            } else if it.kind == .box, let g = it.glyph, g.math != nil {
                paintMath(g.math!, x: cx, y: y, fonts: measurer as? FontSetMeasurer, into: &glyphs, rules: &rules, fills: &fills)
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
            } else if it.kind == .box, let g = it.glyph, g.text.isEmpty, g.math == nil, g.warichuUpper == nil, g.warichuLower == nil {
                cx += it.width
            } else if it.kind == .box, let g = it.glyph, !g.text.isEmpty {
                let gx = cx + g.offsetEm * size
                let role: FontRole = g.role == .latinRoman ? .latinRoman : (Classes.usesJapaneseFont(g.text.unicodeScalars.first ?? " ") ? .jpSerif : .latinRoman)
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
}
