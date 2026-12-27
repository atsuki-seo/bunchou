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
}

public struct MathBox: Sendable {
    public var width: Double
    public var height: Double
    public var depth: Double
    public var italic: Double
    public var draws: [MathDraw]
}

struct MathConstants {
    var upem: Double = 1000
    var values: [String: Double] = [:]
    var italic: [UInt32: Double] = [:]

    func c(_ name: String, size: Double) -> Double {
        (values[name] ?? 0) * size / upem
    }

    func italicCorrection(_ text: String, size: Double) -> Double {
        guard let s = text.unicodeScalars.first else { return 0 }
        return (italic[s.value] ?? 0) * size / upem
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
        case .radical(let inner):
            return layoutRadical(inner, style: style, size: size, fonts: fonts, constants: constants)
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
        }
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
        return MathBox(width: width, height: height, depth: depth, italic: italic, draws: draws)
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
            let shift = constants.c(style == .text || style == .display ? "SuperscriptShiftUp" : "SuperscriptShiftUpCramped", size: size * style.sizeFactor)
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
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws)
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
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws)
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
        let nStyle: MathStyle = style.isDisplay ? .text : .script
        let dStyle: MathStyle = style.isDisplay ? .text : .script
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
        return MathBox(width: width, height: height, depth: depth, italic: 0, draws: draws)
    }

    static func layoutRadical(_ inner: [Noad], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let cramped: MathStyle = style.script == .script && !style.isDisplay ? .script : style
        let body = layout(inner, style: cramped, size: size, fonts: fonts, constants: constants)
        let gap = constants.c(style.isDisplay ? "RadicalDisplayStyleVerticalGap" : "RadicalVerticalGap", size: size)
        let rule = constants.c("RadicalRuleThickness", size: size)
        let extra = constants.c("RadicalExtraAscender", size: size)
        let surdSize = body.height + body.depth + gap + rule
        let surdFont = max(size, surdSize)
        let sb = glyphBox(Atom(cls: .ord, text: "√", upright: false, sub: nil, sup: nil, limits: false), size: surdFont, fonts: fonts, constants: constants)
        let bodyX = sb.width
        var draws = sb.draws
        let bodyY = 0.0
        draws.append(contentsOf: body.draws.map { MathDraw(kind: $0.kind, x: $0.x + bodyX, y: $0.y + bodyY) })
        let ruleY = body.height + gap
        draws.append(MathDraw(kind: .rule(width: body.width + size * 0.1, thickness: rule), x: bodyX, y: ruleY))
        let height = max(sb.height, ruleY + rule + extra)
        let depth = max(sb.depth, body.depth)
        return MathBox(width: bodyX + body.width + size * 0.1, height: height, depth: depth, italic: 0, draws: draws)
    }

    static func layoutFenced(left: String, body: MathBox, right: String, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let delimSize = max(size, body.height + body.depth)
        var draws: [MathDraw] = []
        var x = 0.0
        if !left.isEmpty {
            let lb = glyphBox(Atom(cls: .open, text: left, upright: true, sub: nil, sup: nil, limits: false), size: delimSize, fonts: fonts, constants: constants)
            let y = (body.height - body.depth) / 2 - (lb.height - lb.depth) / 2
            draws.append(contentsOf: lb.draws.map { MathDraw(kind: $0.kind, x: $0.x, y: $0.y + y) })
            x += lb.width
        }
        draws.append(contentsOf: body.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y) })
        x += body.width
        if !right.isEmpty {
            let rb = glyphBox(Atom(cls: .close, text: right, upright: true, sub: nil, sup: nil, limits: false), size: delimSize, fonts: fonts, constants: constants)
            let y = (body.height - body.depth) / 2 - (rb.height - rb.depth) / 2
            draws.append(contentsOf: rb.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + y) })
            x += rb.width
        }
        return MathBox(width: x, height: max(body.height, delimSize * 0.7), depth: max(body.depth, delimSize * 0.3), italic: 0, draws: draws)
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
        return MathBox(width: width, height: totalH / 2 + size * 0.2, depth: totalH / 2, italic: 0, draws: draws)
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
        return MathBox(width: width, height: totalH / 2 + size * 0.2, depth: totalH / 2, italic: 0, draws: draws)
    }

    static func layoutAlign(_ rows: [[[Noad]]], style: MathStyle, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        layoutMatrix(rows, style: style, size: size, fonts: fonts, constants: constants)
    }

    static func layoutDiagram(_ spec: DiagramSpec, size: Double, fonts: FontSetMeasurer, constants: MathConstants) -> MathBox {
        let cols = spec.rows.map(\.count).max() ?? 1
        let cells: [[MathBox]] = spec.rows.map { row in
            row.map { layout($0.body, style: .display, size: size, fonts: fonts, constants: constants) }
        }
        var colW = Array(repeating: size * 3.8, count: cols)
        for row in cells {
            for (c, cell) in row.enumerated() { colW[c] = max(colW[c], cell.width + size * 2.0) }
        }
        let rowH = size * 3.6
        var draws: [MathDraw] = []
        let rows = cells.count
        for (r, row) in cells.enumerated() {
            for (c, cell) in row.enumerated() {
                let x = colW.prefix(c).reduce(0, +) + (colW[c] - cell.width) / 2
                let y = Double(rows - 1 - r) * rowH
                draws.append(contentsOf: cell.draws.map { MathDraw(kind: $0.kind, x: $0.x + x, y: $0.y + y) })
                let arrows = spec.rows[r][c].arrows
                for arrow in arrows {
                    let x1 = colW.prefix(c).reduce(0, +) + colW[c] / 2
                    let y1 = y
                    var x2 = x1
                    var y2 = y1
                    switch arrow.direction {
                    case "r": x2 = colW.prefix(c + 1).reduce(0, +) + (c + 1 < cols ? colW[c + 1] / 2 : colW[c] / 2)
                    case "l": x2 = colW.prefix(max(c - 1, 0)).reduce(0, +) + colW[max(c - 1, 0)] / 2
                    case "d": y2 = y - rowH
                    case "u": y2 = y + rowH
                    default: break
                    }
                    let shaft = shortenedArrow(x1: x1, y1: y1, x2: x2, y2: y2, pad: size * 0.9)
                    draws.append(MathDraw(kind: .line(x2: shaft.ex, y2: shaft.ey, thickness: 0.6, dashed: arrow.dashed), x: shaft.sx, y: shaft.sy))
                    draws.append(contentsOf: arrowHead(shaft: shaft, size: size, twoHeads: arrow.hook == "twoheads"))
                    if !arrow.label.isEmpty {
                        let lb = layout(arrow.label, style: .script, size: size, fonts: fonts, constants: constants)
                        let mx = (shaft.sx + shaft.ex) / 2 - lb.width / 2 + (arrow.swap ? -size * 0.4 : size * 0.15)
                        let my = (shaft.sy + shaft.ey) / 2 + (arrow.swap ? -size * 0.7 : size * 0.25)
                        draws.append(contentsOf: lb.draws.map { MathDraw(kind: $0.kind, x: $0.x + mx, y: $0.y + my) })
                    }
                }
            }
        }
        func centerOf(row: Int, col: Int) -> (Double, Double)? {
            guard row >= 0, row < cells.count, col >= 0, col < cells[row].count else { return nil }
            let x = colW.prefix(col).reduce(0, +) + colW[col] / 2
            let y = Double(rows - 1 - row) * rowH
            return (x, y)
        }
        for path in spec.paths {
            guard let a = centerOf(row: path.fromRow, col: path.fromCol),
                  let b = centerOf(row: path.toRow, col: path.toCol) else { continue }
            let shaft = shortenedArrow(x1: a.0, y1: a.1, x2: b.0, y2: b.1, pad: size * 0.55)
            draws.append(MathDraw(kind: .line(x2: shaft.ex, y2: shaft.ey, thickness: 0.6, dashed: path.dashed), x: shaft.sx, y: shaft.sy))
            draws.append(contentsOf: arrowHead(shaft: shaft, size: size, twoHeads: false))
        }
        let width = colW.reduce(0, +)
        let height = Double(max(rows - 1, 0)) * rowH + size
        return MathBox(width: width, height: height, depth: size * 0.4, italic: 0, draws: draws)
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
        return MathBox(width: x, height: max(height, size * 0.4), depth: depth, italic: italic, draws: draws)
    }

    static func mathGlue(_ a: MathClass, _ b: MathClass, size: Double) -> Double {
        if a == .punct { return size * 0.15 }
        if (a == .bin && (b == .ord || b == .open || b == .inner)) || ((a == .ord || a == .close || a == .inner) && b == .bin) {
            return size * 0.22
        }
        if (a == .rel && (b == .ord || b == .open || b == .inner)) || ((a == .ord || a == .close || a == .inner) && b == .rel) {
            return size * 0.28
        }
        if a == .op && b == .ord { return size * 0.17 }
        return 0
    }

    static func classOf(_ noad: Noad) -> MathClass {
        switch noad {
        case .atom(let a): return a.cls
        case .leftRight: return .inner
        case .frac, .radical, .matrix, .cases: return .inner
        default: return .ord
        }
    }
}
