import Foundation

public struct MathDraw: Sendable {
    public enum Kind: Sendable {
        case glyph(text: String, role: FontRole, size: Double)
        case rule(width: Double, thickness: Double)
        case line(x2: Double, y2: Double, thickness: Double, dashed: Bool)
    }
    public var kind: Kind
    public var x: Double
    public var y: Double
    public var clip: [[(x: Double, y: Double)]] = []
}

public enum MathFillPaint: Sendable, Equatable {
    case solid
    case shade(ShadePaintKind)
    case fading(RGBColor, BuiltinFading)
    case pattern(PatternTile, RGBColor?)
}

public struct MathFillPoly: Sendable {
    public var points: [(x: Double, y: Double)]
    public var paint: MathFillPaint
    public var clip: [[(x: Double, y: Double)]] = []

    public init(points: [(x: Double, y: Double)], paint: MathFillPaint = .solid, clip: [[(x: Double, y: Double)]] = []) {
        self.points = points
        self.paint = paint
        self.clip = clip
    }
}

public struct MathBox: Sendable {
    public var width: Double
    public var height: Double
    public var depth: Double
    public var italic: Double
    public var draws: [MathDraw]
    public var fills: [MathFillPoly]
}

struct DelimVariant {
    var advance: Double
    var uni: UInt32?
}

struct MathConstants {
    var upem: Double = 1000
    var values: [String: Double] = [:]
    var italic: [UInt32: Double] = [:]
    var vertVariants: [UInt32: [DelimVariant]] = [:]
    var minConnectorOverlap: Double = 0

    func c(_ name: String, size: Double) -> Double {
        (values[name] ?? 0) * size / upem
    }

    func italicCorrection(_ text: String, size: Double) -> Double {
        guard let s = text.unicodeScalars.first else { return 0 }
        return (italic[s.value] ?? 0) * size / upem
    }

    func variantGlyph(for text: String, targetHeight: Double, size: Double) -> (text: String, drawSize: Double) {
        guard let scalar = text.unicodeScalars.first,
              let records = vertVariants[scalar.value], !records.isEmpty
        else {
            return (text, max(size, targetHeight))
        }
        let target = targetHeight * upem / size
        var pick = records[0]
        for rec in records where rec.advance >= target {
            pick = rec
            break
        }
        if pick.advance < target { pick = records[records.count - 1] }
        if let uni = pick.uni, let ch = UnicodeScalar(uni) {
            let drawSize = pick.advance * size / upem
            return (String(ch), drawSize)
        }
        return (text, max(size, targetHeight))
    }
}

enum MathTableLoader {
    static func load(fontPath: String) -> MathConstants {
        var constants = MathConstants()
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-math-\(UUID().uuidString).json")
        let script = helper()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = [script, fontPath, work.path]
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = try Data(contentsOf: work)
            try? FileManager.default.removeItem(at: work)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return fallback() }
            constants.upem = (obj["upem"] as? Double) ?? Double(obj["upem"] as? Int ?? 1000)
            if let vals = obj["constants"] as? [String: Any] {
                for (k, v) in vals {
                    if let n = v as? Double { constants.values[k] = n }
                    else if let n = v as? Int { constants.values[k] = Double(n) }
                }
            }
            if let ital = obj["italicCorrection"] as? [String: Any] {
                for (k, v) in ital {
                    if let uni = UInt32(k) {
                        if let n = v as? Double { constants.italic[uni] = n }
                        else if let n = v as? Int { constants.italic[uni] = Double(n) }
                    }
                }
            }
            if let vars = obj["vertVariants"] as? [String: Any] {
                for (k, arr) in vars {
                    guard let uni = UInt32(k), let rows = arr as? [[String: Any]] else { continue }
                    constants.vertVariants[uni] = rows.compactMap { row in
                        let adv: Double
                        if let n = row["advance"] as? Int { adv = Double(n) }
                        else if let n = row["advance"] as? Double { adv = n }
                        else { return nil }
                        let u = row["uni"] as? Int
                        return DelimVariant(advance: Double(adv), uni: u.map(UInt32.init))
                    }
                }
            }
            if let overlap = obj["minConnectorOverlap"] as? Int {
                constants.minConnectorOverlap = Double(overlap)
            } else if let overlap = obj["minConnectorOverlap"] as? Double {
                constants.minConnectorOverlap = overlap
            }
            return constants
        } catch {
            return fallback()
        }
    }

    static func helper() -> String {
        [
            "tools/math_table.py",
            FileManager.default.currentDirectoryPath + "/tools/math_table.py",
            "/home/atsuki/Projects/bunchou/tools/math_table.py",
        ].first { FileManager.default.fileExists(atPath: $0) } ?? "tools/math_table.py"
    }

    static func fallback() -> MathConstants {
        var c = MathConstants()
        c.values = [
            "AxisHeight": 250, "FractionRuleThickness": 40,
            "FractionNumeratorShiftUp": 394, "FractionNumeratorDisplayStyleShiftUp": 677,
            "FractionDenominatorShiftDown": 345, "FractionDenominatorDisplayStyleShiftDown": 686,
            "FractionNumeratorGapMin": 40, "FractionNumDisplayStyleGapMin": 120,
            "FractionDenominatorGapMin": 40, "FractionDenomDisplayStyleGapMin": 120,
            "SuperscriptShiftUp": 363, "SuperscriptShiftUpCramped": 289,
            "SubscriptShiftDown": 247, "SpaceAfterScript": 56,
            "ScriptPercentScaleDown": 70, "ScriptScriptPercentScaleDown": 50,
            "RadicalVerticalGap": 50, "RadicalDisplayStyleVerticalGap": 148,
            "RadicalRuleThickness": 40, "RadicalExtraAscender": 40,
            "UpperLimitGapMin": 200, "LowerLimitGapMin": 167,
            "StackGapMin": 120, "StackDisplayStyleGapMin": 280,
        ]
        return c
    }
}

enum MathLayout {
    static func box(_ source: String, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let noads = (try? MathParse.parse(source)) ?? []
        return layout(noads, style: style, size: size, fonts: fonts, constants: constants)
    }

    static func layout(_ noads: [Noad], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        if noads.count == 1, case .diagram(let spec) = noads[0] {
            return layoutDiagram(spec, size: size, fonts: fonts, constants: constants)
        }
        if noads.count == 1, case .align(let rows) = noads[0] {
            return layoutAlign(rows, style: style, size: size, fonts: fonts, constants: constants)
        }
        var boxes: [MathBox] = []
        var classes: [MathClass] = []
        var currentStyle = style
        for noad in noads {
            if case .style(let s, _) = noad { currentStyle = s; continue }
            let b = layoutNoad(noad, style: currentStyle, size: size, fonts: fonts, constants: constants)
            boxes.append(b)
            classes.append(classOf(noad))
        }
        return hpack(boxes, classes: classes, size: size * currentStyle.sizeFactor)
    }

    static func layoutNoad(_ noad: Noad, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        switch noad {
        case .atom(let atom):
            return layoutAtom(atom, style: style, size: size, fonts: fonts, constants: constants)
        case .list(let inner):
            return layout(inner, style: style, size: size, fonts: fonts, constants: constants)
        case .frac(let num, let den, let forced):
            return layoutFrac(num: num, den: den, style: forced ?? style, size: size, fonts: fonts, constants: constants)
        case .radical(let inner, let index):
            return layoutRadical(inner, index: index, style: style, size: size, fonts: fonts, constants: constants)
        case .leftRight(let left, let body, let right):
            return layoutFenced(left: left, body: layout(body, style: style, size: size, fonts: fonts, constants: constants), right: right, size: size, fonts: fonts, constants: constants)
        case .matrix(let rows, let left, let right):
            let inner = layoutMatrix(rows, style: style, size: size, fonts: fonts, constants: constants)
            return layoutFenced(left: left, body: inner, right: right, size: size, fonts: fonts, constants: constants)
        case .cases(let rows):
            let inner = layoutCases(rows, style: style, size: size, fonts: fonts, constants: constants)
            return layoutFenced(left: "{", body: inner, right: "", size: size, fonts: fonts, constants: constants)
        case .align(let rows):
            return layoutAlign(rows, style: style, size: size, fonts: fonts, constants: constants)
        case .diagram(let spec):
            return layoutDiagram(spec, size: size, fonts: fonts, constants: constants)
        case .style(let s, let inner):
            return layout(inner, style: s, size: size, fonts: fonts, constants: constants)
        case .accent(let kind, let base):
            return layoutAccent(kind: kind, base: base, style: style, size: size, fonts: fonts, constants: constants)
        }
    }

    static func layoutAccent(kind: String, base: [Noad], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let body = layout(base, style: style, size: size, fonts: fonts, constants: constants)
        let drawSize = size * style.sizeFactor * 0.55
        let accentText: String = switch kind {
        case "hat", "widehat": "^"
        case "bar", "overline": "‾"
        case "vec", "overrightarrow": "→"
        case "tilde", "widetilde": "~"
        case "check": "ˇ"
        case "breve": "˘"
        case "acute": "´"
        case "grave": "`"
        default: "^"
        }
        let accentAtom = Atom(cls: .ord, text: accentText, upright: true, sub: nil, sup: nil, limits: false)
        var accent = glyphBox(accentAtom, size: drawSize, fonts: fonts, constants: constants)
        if accent.width < body.width * 0.85 {
            let scale = (body.width * 0.9) / max(accent.width, 0.1)
            accent = glyphBox(accentAtom, size: drawSize * scale, fonts: fonts, constants: constants)
        }
        var gap = constants.c("AccentBaseHeight", size: size * style.sizeFactor)
        if gap <= 0 { gap = size * 0.1 }
        gap = min(gap, size * 0.35)
        let shift = body.height + gap
        var draws = body.draws
        let ax = (max(body.width, accent.width) - accent.width) / 2
        draws.append(contentsOf: accent.draws.map { MathDraw(kind: $0.kind, x: $0.x + ax, y: $0.y + shift) })
        let width = max(body.width, accent.width)
        let height = shift + accent.height
        return MathBox(width: width, height: height, depth: body.depth, italic: 0, draws: draws, fills: [])
    }

    static func layoutAtom(_ atom: Atom, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let drawSize = size * style.sizeFactor
        var nucleus = glyphBox(atom, size: drawSize, fonts: fonts, constants: constants)
        if atom.cls == .op, atom.limits || (style.isDisplay && ["∑", "∫", "∏", "∮", "lim"].contains(atom.text) || operatorsLimits(atom.text)) {
            if style.isDisplay || atom.limits {
                nucleus = glyphBox(atom, size: drawSize * (style.isDisplay ? 1.4 : 1.0), fonts: fonts, constants: constants)
                return attachLimits(nucleus, sub: atom.sub, sup: atom.sup, style: style, size: size, fonts: fonts, constants: constants)
            }
        }
        return attachScripts(nucleus, sub: atom.sub, sup: atom.sup, style: style, size: size, fonts: fonts, constants: constants)
    }

    static func operatorsLimits(_ text: String) -> Bool {
        ["lim", "max", "min"].contains(text)
    }

    static func mathRole(upright: Bool, scalar: Unicode.Scalar) -> FontRole {
        if Classes.usesJapaneseFont(scalar) { return .jpSerif }
        if !upright { return .math }
        if scalar.value < 0x80 { return .latinRoman }
        return .math
    }

    static func glyphBox(_ atom: Atom, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        var width = 0.0
        var draws: [MathDraw] = []
        var x = 0.0
        for s in atom.text.unicodeScalars {
            let useRole = mathRole(upright: atom.upright, scalar: s)
            let adv = fonts.advance(of: s, size: size, role: useRole)
            draws.append(MathDraw(kind: .glyph(text: String(s), role: useRole, size: size), x: x, y: 0))
            x += adv
            width += adv
        }
        let italic = atom.upright ? 0 : constants.italicCorrection(atom.text, size: size)
        let height = size * 0.7
        let depth = atom.text.contains(where: { "gjpqyγημρψφ".contains($0) }) ? size * 0.2 : size * 0.05
        return MathBox(width: width, height: height, depth: depth, italic: italic, draws: draws, fills: [])
    }

    static func attachScripts(_ nucleus: MathBox, sub: [Noad]?, sup: [Noad]?, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        if sub == nil && sup == nil { return nucleus }
        let scriptStyle = style.script
        let scriptSize = size
        var draws = nucleus.draws
        var width = nucleus.width
        var height = nucleus.height
        var depth = nucleus.depth
        if let sup {
            let sb = layout(sup, style: scriptStyle, size: scriptSize, fonts: fonts, constants: constants)
            let upright = !style.isCramped && (style.level == .text || style.level == .display)
            let shift = constants.c(upright ? "SuperscriptShiftUp" : "SuperscriptShiftUpCramped", size: size * style.sizeFactor)
            let x = nucleus.width + nucleus.italic
            draws.append(contentsOf: sb.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + shift) })
            width = max(width, x + sb.width)
            height = max(height, shift + sb.height)
        }
        if let sub {
            let sb = layout(sub, style: scriptStyle, size: scriptSize, fonts: fonts, constants: constants)
            var shift = constants.c("SubscriptShiftDown", size: size * style.sizeFactor)
            if sup != nil {
                let gap = constants.c("SubSuperscriptGapMin", size: size * style.sizeFactor)
                shift = max(shift, sb.height + gap)
            }
            let x = nucleus.width
            draws.append(contentsOf: sb.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y - shift) })
            width = max(width, x + sb.width + constants.c("SpaceAfterScript", size: size * style.sizeFactor))
            depth = max(depth, shift + sb.depth)
        } else {
            width += constants.c("SpaceAfterScript", size: size * style.sizeFactor) * 0.3
        }
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws, fills: [])
    }

    static func attachLimits(_ nucleus: MathBox, sub: [Noad]?, sup: [Noad]?, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        var draws = nucleus.draws
        var width = nucleus.width
        var height = nucleus.height
        var depth = nucleus.depth
        if let sup {
            let sb = layout(sup, style: style.script, size: size, fonts: fonts, constants: constants)
            let gap = constants.c("UpperLimitGapMin", size: size)
            let y = nucleus.height + gap + sb.depth
            let x = (nucleus.width - sb.width) / 2
            draws.append(contentsOf: sb.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + y) })
            width = max(width, sb.width)
            height = y + sb.height
        }
        if let sub {
            let sb = layout(sub, style: style.script, size: size, fonts: fonts, constants: constants)
            let gap = constants.c("LowerLimitGapMin", size: size)
            let y = -(nucleus.depth + gap + sb.height)
            let x = (max(width, nucleus.width) - sb.width) / 2
            draws.append(contentsOf: sb.draws.map { MathDraw(kind: $0.kind, x: $0.x + max(0, x), y: $0.y + y) })
            width = max(width, sb.width)
            depth = -y + sb.depth
        }
        draws = recenterNucleus(draws, nucleusDrawCount: nucleus.draws.count, nucleusWidth: nucleus.width, boxWidth: width)
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws, fills: [])
    }

    static func recenterNucleus(_ draws: [MathDraw], nucleusDrawCount: Int, nucleusWidth: Double, boxWidth: Double) -> [MathDraw] {
        guard boxWidth > nucleusWidth else { return draws }
        let dx = (boxWidth - nucleusWidth) / 2
        return draws.enumerated().map { i, d in
            if i < nucleusDrawCount { return MathDraw(kind: d.kind, x: d.x + dx, y: d.y) }
            return d
        }
    }

    static func layoutFrac(num: [Noad], den: [Noad], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let nStyle = MathStyle.fractionNumerator(from: style)
        let dStyle = MathStyle.fractionDenominator(from: style)
        let nb = layout(num, style: nStyle, size: size, fonts: fonts, constants: constants)
        let db = layout(den, style: dStyle, size: size, fonts: fonts, constants: constants)
        let axis = constants.c("AxisHeight", size: size)
        let rule = constants.c("FractionRuleThickness", size: size)
        let numShift = constants.c(style.isDisplay ? "FractionNumeratorDisplayStyleShiftUp" : "FractionNumeratorShiftUp", size: size)
        let denShift = constants.c(style.isDisplay ? "FractionDenominatorDisplayStyleShiftDown" : "FractionDenominatorShiftDown", size: size)
        let width = max(nb.width, db.width) + size * 0.2
        var draws: [MathDraw] = []
        let nx = (width - nb.width) / 2
        let dx = (width - db.width) / 2
        draws.append(contentsOf: nb.draws.map { MathDraw(kind: $0.kind, x: $0.x + nx, y: $0.y + numShift) })
        draws.append(MathDraw(kind: .rule(width: width, thickness: rule), x: 0, y: axis))
        draws.append(contentsOf: db.draws.map { MathDraw(kind: $0.kind, x: $0.x + dx, y: $0.y - denShift) })
        let height = numShift + nb.height
        let depth = denShift + db.depth
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws, fills: [])
    }

    static func layoutRadical(_ inner: [Noad], index: [Noad]?, style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let body = layout(inner, style: style.crampedStyle, size: size, fonts: fonts, constants: constants)
        let gap = constants.c(style.isDisplay ? "RadicalDisplayStyleVerticalGap" : "RadicalVerticalGap", size: size)
        let rule = constants.c("RadicalRuleThickness", size: size)
        let extra = constants.c("RadicalExtraAscender", size: size)
        let innerSpan = body.height + body.depth
        let surdPick = constants.variantGlyph(for: "√", targetHeight: innerSpan + gap + rule, size: size)
        let drawSize = max(surdPick.drawSize, (innerSpan + gap + rule) * 1.18)
        let sb = glyphBox(Atom(cls: .ord, text: surdPick.text, upright: false, sub: nil, sup: nil, limits: false), size: drawSize, fonts: fonts, constants: constants)
        var bodyX = sb.width
        let ruleY = body.height + gap
        let surdY = ruleY + rule - drawSize * 0.72
        var draws = sb.draws.map { MathDraw(kind: $0.kind, x: $0.x, y: $0.y + surdY) }
        var indexX = 0.0
        if let index, !index.isEmpty {
            let ib = layout(index, style: .scriptScript, size: size, fonts: fonts, constants: constants)
            indexX = ib.width + size * 0.05
            bodyX += indexX
            let shift = constants.c("SuperscriptShiftUpCramped", size: size * MathStyle.scriptScript.sizeFactor)
            draws.append(contentsOf: ib.draws.map { MathDraw(kind: $0.kind, x: $0.x, y: $0.y + shift) })
        }
        draws.append(contentsOf: body.draws.map { MathDraw(kind: $0.kind, x: $0.x + bodyX, y: $0.y) })
        draws.append(MathDraw(kind: .rule(width: body.width + size * 0.1, thickness: rule), x: bodyX, y: ruleY))
        let height = max(surdY + sb.height, ruleY + rule + extra)
        let depth = max(max(0, -surdY) + sb.depth, body.depth)
        return MathBox(width: bodyX + body.width + size * 0.1, height: height, depth: depth, italic: 0, draws: draws, fills: [])
    }

    static func layoutDelim(_ text: String, body: MathBox, size: Double, fonts: FontSetMeasurer, constants: MathConstants, cls: MathClass) -> (box: MathBox, width: Double) {
        let target = body.height + body.depth
        let pick = constants.variantGlyph(for: text, targetHeight: target, size: size)
        let box = glyphBox(Atom(cls: cls, text: pick.text, upright: true, sub: nil, sup: nil, limits: false), size: pick.drawSize, fonts: fonts, constants: constants)
        return (box, box.width)
    }

    static func layoutFenced(left: String, body: MathBox, right: String, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        var draws: [MathDraw] = []
        var x = 0.0
        var height = body.height
        var depth = body.depth
        if !left.isEmpty {
            let (lb, w) = layoutDelim(left, body: body, size: size, fonts: fonts, constants: constants, cls: .open)
            let y = (body.height - body.depth) / 2 - (lb.height - lb.depth) / 2
            draws.append(contentsOf: lb.draws.map { MathDraw(kind: $0.kind, x: $0.x, y: $0.y + y) })
            x += w
            height = max(height, lb.height)
            depth = max(depth, lb.depth)
        }
        draws.append(contentsOf: body.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y) })
        x += body.width
        if !right.isEmpty {
            let (rb, w) = layoutDelim(right, body: body, size: size, fonts: fonts, constants: constants, cls: .close)
            let y = (body.height - body.depth) / 2 - (rb.height - rb.depth) / 2
            draws.append(contentsOf: rb.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + y) })
            x += w
            height = max(height, rb.height)
            depth = max(depth, rb.depth)
        }
        return MathBox(width: x, height: height, depth: depth, italic: 0, draws: draws, fills: [])
    }

    static func layoutMatrix(_ rows: [[[Noad]]], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let cellStyle: MathStyle = style.isDisplay ? .text : style
        let laid = rows.map { row in row.map { layout($0, style: cellStyle, size: size, fonts: fonts, constants: constants) } }
        let cols = laid.map(\.count).max() ?? 0
        var colW = Array(repeating: 0.0, count: cols)
        var rowH = Array(repeating: 0.0, count: laid.count)
        var rowD = Array(repeating: 0.0, count: laid.count)
        for (r, row) in laid.enumerated() {
            for (c, cell) in row.enumerated() {
                colW[c] = max(colW[c], cell.width)
                rowH[r] = max(rowH[r], cell.height)
                rowD[r] = max(rowD[r], cell.depth)
            }
        }
        let gapX = size * 0.6
        let gapY = size * 0.35
        var draws: [MathDraw] = []
        var y = 0.0
        let totalH = zip(rowH, rowD).map(+).reduce(0, +) + gapY * Double(max(laid.count - 1, 0))
        y = totalH / 2 - (rowH.first ?? 0)
        for (r, row) in laid.enumerated() {
            var x = 0.0
            for (c, cell) in row.enumerated() {
                let cx = x + (colW[c] - cell.width) / 2
                draws.append(contentsOf: cell.draws.map { MathDraw(kind: $0.kind, x: $0.x + cx, y: $0.y + y) })
                x += colW[c] + gapX
            }
            if r + 1 < laid.count {
                y -= rowD[r] + gapY + rowH[r + 1]
            }
        }
        let width = colW.reduce(0, +) + gapX * Double(max(cols - 1, 0))
        return MathBox(width: width, height: totalH / 2 + size * 0.2, depth: totalH / 2, italic: 0, draws: draws, fills: [])
    }

    static func layoutCases(_ rows: [[[Noad]]], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let cellStyle: MathStyle = style.isDisplay ? .text : style
        let laid = rows.map { row in row.map { layout($0, style: cellStyle, size: size, fonts: fonts, constants: constants) } }
        let cols = laid.map(\.count).max() ?? 0
        var colW = Array(repeating: 0.0, count: cols)
        var rowH = Array(repeating: 0.0, count: laid.count)
        var rowD = Array(repeating: 0.0, count: laid.count)
        for (r, row) in laid.enumerated() {
            for (c, cell) in row.enumerated() {
                colW[c] = max(colW[c], cell.width)
                rowH[r] = max(rowH[r], cell.height)
                rowD[r] = max(rowD[r], cell.depth)
            }
        }
        let gapX = size * 1.0
        let gapY = size * 0.35
        var draws: [MathDraw] = []
        let totalH = zip(rowH, rowD).map(+).reduce(0, +) + gapY * Double(max(laid.count - 1, 0))
        var y = totalH / 2 - (rowH.first ?? 0)
        for (r, row) in laid.enumerated() {
            var x = 0.0
            for (c, cell) in row.enumerated() {
                draws.append(contentsOf: cell.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + y) })
                x += colW[c] + gapX
            }
            if r + 1 < laid.count {
                y -= rowD[r] + gapY + rowH[r + 1]
            }
        }
        let width = colW.reduce(0, +) + gapX * Double(max(cols - 1, 0))
        return MathBox(width: width, height: totalH / 2 + size * 0.2, depth: totalH / 2, italic: 0, draws: draws, fills: [])
    }

    static func layoutAlign(_ rows: [[[Noad]]], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let cellStyle: MathStyle = style.isDisplay ? .text : style
        let laid = rows.map { row in row.map { layout($0, style: cellStyle, size: size, fonts: fonts, constants: constants) } }
        let colCount = laid.map(\.count).max() ?? 0
        var colW = Array(repeating: 0.0, count: colCount)
        var rowH = Array(repeating: 0.0, count: laid.count)
        var rowD = Array(repeating: 0.0, count: laid.count)
        for (r, row) in laid.enumerated() {
            for (c, cell) in row.enumerated() {
                colW[c] = max(colW[c], cell.width)
                rowH[r] = max(rowH[r], cell.height)
                rowD[r] = max(rowD[r], cell.depth)
            }
        }
        let gapX = size * 0.55
        var draws: [MathDraw] = []
        let totalH = zip(rowH, rowD).map(+).reduce(0, +) + size * 0.35 * Double(max(laid.count - 1, 0))
        var y = totalH / 2 - (rowH.first ?? 0)
        for (r, row) in laid.enumerated() {
            var x = 0.0
            for (c, cell) in row.enumerated() {
                let cellX: Double
                if c % 2 == 0 {
                    cellX = x + colW[c] - cell.width
                } else {
                    cellX = x
                }
                draws.append(contentsOf: cell.draws.map { MathDraw(kind: $0.kind, x: $0.x + cellX, y: $0.y + y) })
                x += colW[c] + gapX
            }
            if r + 1 < laid.count {
                y -= rowD[r] + size * 0.35 + rowH[r + 1]
            }
        }
        let width = colW.reduce(0, +) + gapX * Double(max(colCount - 1, 0))
        return MathBox(width: width, height: totalH / 2 + size * 0.2, depth: totalH / 2, italic: 0, draws: draws, fills: [])
    }

    static func layoutDiagram(_ spec: DiagramSpec, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        _ = fonts
        _ = constants
        let scale = size / 10.0
        let picture = DiagramAdapter.diagramSpecToPicture(spec)
        let scoped = PicturePicture(body: [
            .scope(ScopeSpec(transforms: [.scale(x: scale, y: scale)], children: picture.body)),
        ])
        let program = PictureLower.lower(scoped)
        let painted = PicturePaint.mathBox(from: program, lineWidthPt: 0.6 * scale)
        return MathBox(
            width: painted.width,
            height: painted.height,
            depth: size * 0.4,
            italic: 0,
            draws: painted.draws,
            fills: painted.fills
        )
    }

    struct ArrowShaft {
        var sx: Double
        var sy: Double
        var ex: Double
        var ey: Double
        var ux: Double
        var uy: Double
    }

    static func shortenedArrow(x1: Double, y1: Double, x2: Double, y2: Double, pad: Double) -> ArrowShaft {
        let dx = x2 - x1
        let dy = y2 - y1
        let len = max(hypot(dx, dy), 0.1)
        let ux = dx / len
        let uy = dy / len
        return ArrowShaft(
            sx: x1 + ux * pad,
            sy: y1 + uy * pad,
            ex: x2 - ux * pad,
            ey: y2 - uy * pad,
            ux: ux,
            uy: uy
        )
    }

    static func arrowHead(shaft: ArrowShaft, size: Double, twoHeads: Bool) -> [MathDraw] {
        let ah = size * 0.28
        var draws = [
            MathDraw(kind: .line(x2: shaft.ex - shaft.ux * ah - shaft.uy * ah * 0.5, y2: shaft.ey - shaft.uy * ah + shaft.ux * ah * 0.5, thickness: 0.6, dashed: false), x: shaft.ex, y: shaft.ey),
            MathDraw(kind: .line(x2: shaft.ex - shaft.ux * ah + shaft.uy * ah * 0.5, y2: shaft.ey - shaft.uy * ah - shaft.ux * ah * 0.5, thickness: 0.6, dashed: false), x: shaft.ex, y: shaft.ey),
        ]
        if twoHeads {
            draws.append(MathDraw(kind: .line(x2: shaft.ex - shaft.ux * ah * 1.6 - shaft.uy * ah * 0.5, y2: shaft.ey - shaft.uy * ah * 1.6 + shaft.ux * ah * 0.5, thickness: 0.6, dashed: false), x: shaft.ex - shaft.ux * ah * 0.6, y: shaft.ey - shaft.uy * ah * 0.6))
        }
        return draws
    }

    static func hpack(_ boxes: [MathBox], classes: [MathClass], size: Double) -> MathBox {
        var draws: [MathDraw] = []
        var x = 0.0
        var height = 0.0
        var depth = 0.0
        var italic = 0.0
        for (i, box) in boxes.enumerated() {
            if i > 0 {
                x += mathGlue(classes[i - 1], classes[i], size: size)
            }
            draws.append(contentsOf: box.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y) })
            x += box.width
            height = max(height, box.height)
            depth = max(depth, box.depth)
            italic = box.italic
        }
        return MathBox(width: x, height: max(height, size * 0.4), depth: depth, italic: italic, draws: draws, fills: [])
    }

    /// TeXbook Appendix G thin/med/thick = 3/4/5 mu at text size.
    private static let glueMu: [[UInt8]] = [
        //        ord op  bin rel open close punct inner
        /*ord*/   [0, 3, 0, 5, 0, 0, 0, 3],
        /*op*/    [3, 3, 0, 5, 0, 0, 0, 3],
        /*bin*/   [4, 4, 0, 0, 4, 0, 0, 4],
        /*rel*/   [5, 5, 0, 0, 0, 0, 0, 5],
        /*open*/  [0, 0, 0, 0, 0, 0, 0, 0],
        /*close*/ [0, 3, 4, 5, 0, 0, 0, 3],
        /*punct*/ [3, 3, 0, 3, 3, 3, 1, 3],
        /*inner*/ [3, 3, 4, 5, 3, 0, 3, 3],
    ]

    static func mathGlue(_ a: MathClass, _ b: MathClass, size: Double) -> Double {
        let mu = glueMu[classIndex(a)][classIndex(b)]
        return Double(mu) * size / 18.0
    }

    private static func classIndex(_ c: MathClass) -> Int {
        switch c {
        case .ord: return 0
        case .op: return 1
        case .bin: return 2
        case .rel: return 3
        case .open: return 4
        case .close: return 5
        case .punct: return 6
        case .inner: return 7
        }
    }

    static func classOf(_ noad: Noad) -> MathClass {
        switch noad {
        case .atom(let a): return a.cls
        case .leftRight: return .inner
        case .frac, .radical, .matrix, .cases, .accent: return .inner
        default: return .ord
        }
    }
}
