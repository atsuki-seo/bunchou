import Foundation

public enum MathClass: Sendable {
    case ord, op, bin, rel, open, close, punct, inner
}

public indirect enum Noad: Sendable {
    case atom(Atom)
    case list([Noad])
    case frac(num: [Noad], den: [Noad], style: MathStyle?)
    case radical([Noad], index: [Noad]?)
    case leftRight(left: String, body: [Noad], right: String)
    case matrix(rows: [[[Noad]]], left: String, right: String)
    case cases([[[Noad]]])
    case align([[ [Noad] ]])
    case diagram(DiagramSpec)
    case style(MathStyle, [Noad])
    case accent(kind: String, base: [Noad])
}

public struct Atom: Sendable {
    var cls: MathClass
    var text: String
    var upright: Bool
    var sub: [Noad]?
    var sup: [Noad]?
    var limits: Bool
}

public struct MathStyle: Sendable, Equatable {
    public enum Level: UInt8, Sendable { case display, text, script, scriptScript }

    var level: Level
    var isCramped: Bool

    public static let display = MathStyle(level: .display, isCramped: false)
    public static let text = MathStyle(level: .text, isCramped: false)
    static let script = MathStyle(level: .script, isCramped: false)
    static let scriptScript = MathStyle(level: .scriptScript, isCramped: false)

    var crampedStyle: MathStyle {
        switch level {
        case .display: return MathStyle(level: .text, isCramped: true)
        case .text: return MathStyle(level: .text, isCramped: true)
        case .script: return MathStyle(level: .script, isCramped: true)
        case .scriptScript: return MathStyle(level: .scriptScript, isCramped: true)
        }
    }

    var sizeFactor: Double {
        switch level {
        case .display, .text: return 1
        case .script: return 0.7
        case .scriptScript: return 0.5
        }
    }

    var isDisplay: Bool { level == .display }

    var script: MathStyle {
        let next: Level = switch level {
        case .display, .text: .script
        case .script: .scriptScript
        case .scriptScript: .scriptScript
        }
        return MathStyle(level: next, isCramped: isCramped)
    }

    static func fractionNumerator(from parent: MathStyle) -> MathStyle {
        switch parent.level {
        case .display: return .text
        case .text: return .script
        case .script: return .scriptScript
        case .scriptScript: return .scriptScript
        }
    }

    static func fractionDenominator(from parent: MathStyle) -> MathStyle {
        fractionNumerator(from: parent).crampedStyle
    }
}

public struct DiagramSpec: Sendable {
    var rows: [[DiagramCell]]
    var paths: [DiagramPath]
}

public struct DiagramPath: Sendable {
    var fromRow: Int
    var fromCol: Int
    var toRow: Int
    var toCol: Int
    var dashed: Bool
}

public struct DiagramCell: Sendable {
    var body: [Noad]
    var arrows: [DiagramArrow]
}

public struct DiagramArrow: Sendable {
    var direction: String
    var label: [Noad]
    var swap: Bool
    var dashed: Bool
    var hook: String?
}

public enum MathParse {
    public static func parse(_ source: String) throws -> [Noad] {
        var p = Parser(chars: Array(source))
        let nodes = try p.parseList(stop: nil)
        return nodes
    }

    struct Parser {
        var chars: [Character]
        var i = 0

        mutating func parseList(stop: Character?) throws -> [Noad] {
            var out: [Noad] = []
            while i < chars.count {
                skipSpace()
                if i >= chars.count { break }
                if let stop, chars[i] == stop { break }
                if chars[i] == "}" { break }
                if startsEnd() { break }
                if chars[i] == "&" || (i + 1 < chars.count && chars[i] == "\\" && chars[i + 1] == "\\") { break }
                var node = try parseAtomOrCommand()
                skipSpace()
                var sub: [Noad]?
                var sup: [Noad]?
                while i < chars.count, chars[i] == "^" || chars[i] == "_" {
                    let isSup = chars[i] == "^"
                    i += 1
                    let piece = try parseScript()
                    if isSup { sup = piece } else { sub = piece }
                    skipSpace()
                }
                if sub != nil || sup != nil {
                    node = attach(node, sub: sub, sup: sup)
                }
                out.append(node)
            }
            return out
        }

        mutating func parseAtomOrCommand() throws -> Noad {
            skipSpace()
            guard i < chars.count else { return .list([]) }
            let c = chars[i]
            if c == "{" {
                i += 1
                let inner = try parseList(stop: "}")
                if i < chars.count, chars[i] == "}" { i += 1 }
                return .list(inner)
            }
            if c == "\\" {
                return try parseCommand()
            }
            i += 1
            return .atom(atom(for: c))
        }

        mutating func parseScript() throws -> [Noad] {
            skipSpace()
            if i < chars.count, chars[i] == "{" {
                i += 1
                let inner = try parseList(stop: "}")
                if i < chars.count, chars[i] == "}" { i += 1 }
                return inner
            }
            return [try parseAtomOrCommand()]
        }

        mutating func parseCommand() throws -> Noad {
            i += 1
            if i < chars.count, chars[i] == "\\" {
                i += 1
                return .atom(Atom(cls: .ord, text: "", upright: true, sub: nil, sup: nil, limits: false))
            }
            if i < chars.count, !chars[i].isLetter {
                let c = chars[i]
                i += 1
                switch c {
                case ",", ":", ";", " ":
                    return .atom(Atom(cls: .punct, text: "\u{2009}", upright: true, sub: nil, sup: nil, limits: false))
                case "!":
                    return .atom(Atom(cls: .ord, text: "", upright: true, sub: nil, sup: nil, limits: false))
                case "{":
                    return .atom(Atom(cls: .open, text: "{", upright: true, sub: nil, sup: nil, limits: false))
                case "}":
                    return .atom(Atom(cls: .close, text: "}", upright: true, sub: nil, sup: nil, limits: false))
                default:
                    return .atom(Atom(cls: .ord, text: String(c), upright: true, sub: nil, sup: nil, limits: false))
                }
            }
            var name = ""
            while i < chars.count, chars[i].isLetter { name.append(chars[i]); i += 1 }
            switch name {
            case "frac", "dfrac", "tfrac":
                let num = try parseGroup()
                let den = try parseGroup()
                let style: MathStyle? = name == "dfrac" ? .display : (name == "tfrac" ? .text : nil)
                return .frac(num: num, den: den, style: style)
            case "sqrt":
                var index: [Noad]?
                skipSpace()
                if i < chars.count, chars[i] == "[" {
                    i += 1
                    index = try parseList(stop: "]")
                    if i < chars.count, chars[i] == "]" { i += 1 }
                }
                return .radical(try parseGroup(), index: index)
            case "left":
                let left = try parseDelim()
                let body = try parseUntilRight()
                let right = try parseDelim()
                return .leftRight(left: left, body: body, right: right)
            case "right":
                return .list([])
            case "mathrm", "operatorname", "mathbf", "mathit", "mathsf", "mathtt":
                let inner = try parseGroup()
                return .list(uprightify(inner, upright: name != "mathit", bold: name == "mathbf"))
            case "text":
                let raw = try parseRawGroup()
                return .atom(Atom(cls: .ord, text: raw, upright: true, sub: nil, sup: nil, limits: false))
            case "begin":
                return try parseEnv()
            case "end":
                let ended = try parseRawGroup()
                throw ParseError.message("unexpected \\end{\(ended)}")
            case "displaystyle":
                return .style(.display, [])
            case "textstyle":
                return .style(.text, [])
            case "hat", "widehat", "check", "breve", "acute", "grave", "tilde", "widetilde", "bar", "overline", "vec", "overrightarrow":
                return .accent(kind: name, base: try parseGroup())
            case "quad":
                return .atom(Atom(cls: .ord, text: "\u{2003}", upright: true, sub: nil, sup: nil, limits: false))
            case "qquad":
                return .atom(Atom(cls: .ord, text: "\u{2003}\u{2003}", upright: true, sub: nil, sup: nil, limits: false))
            case "limits":
                return .atom(Atom(cls: .ord, text: "", upright: true, sub: nil, sup: nil, limits: true))
            default:
                if let op = operators[name] {
                    return .atom(Atom(cls: .op, text: op, upright: true, sub: nil, sup: nil, limits: ["lim", "max", "min", "sup"].contains(name)))
                }
                if let sym = symbols[name] {
                    let italicGreek = [
                        "alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta",
                        "iota", "kappa", "lambda", "mu", "nu", "xi", "pi", "rho", "sigma",
                        "tau", "upsilon", "phi", "chi", "psi", "omega", "partial",
                    ].contains(name)
                    return .atom(Atom(cls: symbolClass(name), text: sym, upright: !italicGreek, sub: nil, sup: nil, limits: ["sum", "int", "prod", "oint"].contains(name)))
                }
                return .atom(Atom(cls: .ord, text: name, upright: true, sub: nil, sup: nil, limits: false))
            }
        }

        mutating func parseEnv() throws -> Noad {
            let env = try parseRawGroup()
            switch env {
            case "pmatrix", "bmatrix", "matrix", "vmatrix":
                let (left, right): (String, String) = {
                    switch env {
                    case "pmatrix": return ("(", ")")
                    case "bmatrix": return ("[", "]")
                    case "vmatrix": return ("|", "|")
                    default: return ("", "")
                    }
                }()
                let rows = try parseMatrix(endEnv: env)
                return .matrix(rows: rows, left: left, right: right)
            case "cases":
                let rows = try parseMatrix(endEnv: env)
                return .cases(rows)
            case "align", "aligned", "gather", "equation", "split", "multline":
                let rows = try parseAlign(endEnv: env)
                return .align(rows)
            case "array", "subarray":
                skipSpace()
                if i < chars.count, chars[i] == "{" {
                    _ = try parseRawGroup()
                }
                let rows = try parseMatrix(endEnv: env)
                return .matrix(rows: rows, left: "", right: "")
            case "diagram", "tikzcd":
                return .diagram(try parseDiagram(endEnv: env))
            default:
                let body = try parseUntilEnd(env)
                return .list(body)
            }
        }

        mutating func parseMatrix(endEnv: String) throws -> [[[Noad]]] {
            var rows: [[[Noad]]] = []
            var row: [[Noad]] = []
            while i < chars.count {
                skipSpace()
                if startsEnd() { try consumeEnd(expected: endEnv); break }
                let cell = try parseList(stop: nil)
                row.append(cell)
                skipSpace()
                if i < chars.count, chars[i] == "&" { i += 1; continue }
                if peekRowBreak() {
                    i += 2
                    rows.append(row)
                    row = []
                    continue
                }
                if startsEnd() { try consumeEnd(expected: endEnv); rows.append(row); return rows }
                if i >= chars.count { break }
            }
            if !row.isEmpty { rows.append(row) }
            return rows
        }

        mutating func parseAlign(endEnv: String) throws -> [[[Noad]]] {
            var rows: [[[Noad]]] = []
            while i < chars.count {
                skipSpace()
                if startsEnd() { try consumeEnd(expected: endEnv); break }
                var cols: [[Noad]] = []
                while true {
                    cols.append(try parseList(stop: nil))
                    skipSpace()
                    if i < chars.count, chars[i] == "&" { i += 1; continue }
                    break
                }
                rows.append(cols)
                skipSpace()
                if peekRowBreak() { i += 2; continue }
                if startsEnd() { try consumeEnd(expected: endEnv); break }
            }
            return rows
        }

        mutating func parseDiagram(endEnv: String) throws -> DiagramSpec {
            var rows: [[DiagramCell]] = []
            var row: [DiagramCell] = []
            while i < chars.count {
                skipSpace()
                if startsEnd() { try consumeEnd(expected: endEnv); break }
                var body: [Noad] = []
                var arrows: [DiagramArrow] = []
                while i < chars.count {
                    skipSpace()
                    if startsEnd() || (i < chars.count && chars[i] == "&") || peekRowBreak() { break }
                    if peekCommand("arrow") {
                        arrows.append(try parseArrow())
                        continue
                    }
                    var node = try parseAtomOrCommand()
                    skipSpace()
                    var sub: [Noad]?
                    var sup: [Noad]?
                    while i < chars.count, chars[i] == "^" || chars[i] == "_" {
                        let isSup = chars[i] == "^"
                        i += 1
                        let piece = try parseScript()
                        if isSup { sup = piece } else { sub = piece }
                    }
                    if sub != nil || sup != nil { node = attach(node, sub: sub, sup: sup) }
                    body.append(node)
                }
                row.append(DiagramCell(body: body, arrows: arrows))
                skipSpace()
                if i < chars.count, chars[i] == "&" { i += 1; continue }
                if peekRowBreak() {
                    i += 2
                    rows.append(row)
                    row = []
                    continue
                }
            }
            if !row.isEmpty { rows.append(row) }
            var paths: [DiagramPath] = []
            while i < chars.count {
                skipSpace()
                if startsEnd() { try consumeEnd(expected: endEnv); break }
                if peekCommand("draw") || peekCommand("path") {
                    paths.append(try parseDrawPath())
                    continue
                }
                if peekCommand("node") {
                    try parseDiagramNode(into: &rows)
                    continue
                }
                break
            }
            return DiagramSpec(rows: rows, paths: paths)
        }

        mutating func parseDrawPath() throws -> DiagramPath {
            _ = readCommandName()
            skipSpace()
            let from = try parseGridCoord()
            skipSpace()
            if i + 1 < chars.count, chars[i] == "-", chars[i + 1] == "-" { i += 2 }
            skipSpace()
            let to = try parseGridCoord()
            var dashed = false
            skipSpace()
            while i < chars.count, chars[i] != ";" && !startsEnd() {
                if remainingHas("dashed") { dashed = true }
                i += 1
            }
            if i < chars.count, chars[i] == ";" { i += 1 }
            return DiagramPath(fromRow: from.0, fromCol: from.1, toRow: to.0, toCol: to.1, dashed: dashed)
        }

        mutating func parseGridCoord() throws -> (Int, Int) {
            guard i < chars.count, chars[i] == "(" else { throw ParseError.message("missing coordinate") }
            i += 1
            var raw = ""
            while i < chars.count, chars[i] != ")" { raw.append(chars[i]); i += 1 }
            if i < chars.count { i += 1 }
            let parts = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let r = Int(parts.first ?? "0") ?? 0
            let c = Int(parts.dropFirst().first ?? "0") ?? 0
            return (r, c)
        }

        func remainingHas(_ needle: String) -> Bool {
            let tail = String(chars[i...])
            return tail.contains(needle)
        }

        mutating func parseDiagramNode(into rows: inout [[DiagramCell]]) throws {
            _ = readCommandName()
            skipSpace()
            if peekCommand("at") {
                _ = readCommandName()
                skipSpace()
                let (r, c) = try parseGridCoord()
                skipSpace()
                guard i < chars.count, chars[i] == "{" else { throw ParseError.message("node is missing a body") }
                i += 1
                let body = try parseList(stop: "}")
                if i < chars.count, chars[i] == "}" { i += 1 }
                while rows.count <= r { rows.append([]) }
                while rows[r].count <= c { rows[r].append(DiagramCell(body: [], arrows: [])) }
                rows[r][c] = DiagramCell(body: body, arrows: rows[r][c].arrows)
            }
        }

        mutating func parseArrow() throws -> DiagramArrow {
            _ = readCommandName()
            skipSpace()
            var direction = "r"
            var label: [Noad] = []
            var swap = false
            var dashed = false
            var hook: String?
            if i < chars.count, chars[i] == "[" {
                i += 1
                var raw = ""
                var depth = 1
                while i < chars.count, depth > 0 {
                    if chars[i] == "[" { depth += 1 }
                    if chars[i] == "]" { depth -= 1; if depth == 0 { i += 1; break } }
                    raw.append(chars[i]); i += 1
                }
                let parts = splitArrow(raw)
                for p in parts {
                    let t = p.trimmingCharacters(in: .whitespaces)
                    if t == "r" || t == "l" || t == "d" || t == "u" { direction = t }
                    else if t.hasPrefix("\"") {
                        var s = t
                        if s.hasSuffix("'") { swap = true; s.removeLast() }
                        if s.hasPrefix("\"") { s.removeFirst() }
                        if s.hasSuffix("\"") { s.removeLast() }
                        label = (try? MathParse.parse(s)) ?? []
                    } else if t.contains("dashed") { dashed = true }
                    else if t.contains("hook") { hook = "hook" }
                    else if t.contains("two heads") { hook = "twoheads" }
                    else if t.hasSuffix("'") { swap = true }
                }
            }
            return DiagramArrow(direction: direction, label: label, swap: swap, dashed: dashed, hook: hook)
        }

        mutating func parseUntilRight() throws -> [Noad] {
            var out: [Noad] = []
            while i < chars.count {
                skipSpace()
                if peekCommand("right") {
                    _ = readCommandName()
                    return out
                }
                var node = try parseAtomOrCommand()
                skipSpace()
                var sub: [Noad]?; var sup: [Noad]?
                while i < chars.count, chars[i] == "^" || chars[i] == "_" {
                    let isSup = chars[i] == "^"
                    i += 1
                    let piece = try parseScript()
                    if isSup { sup = piece } else { sub = piece }
                }
                if sub != nil || sup != nil { node = attach(node, sub: sub, sup: sup) }
                out.append(node)
            }
            return out
        }

        mutating func parseUntilEnd(_ env: String) throws -> [Noad] {
            var out: [Noad] = []
            while i < chars.count {
                skipSpace()
                if startsEnd() { try consumeEnd(expected: env); break }
                out.append(try parseAtomOrCommand())
            }
            return out
        }

        mutating func parseGroup() throws -> [Noad] {
            skipSpace()
            if i < chars.count, chars[i] == "{" {
                i += 1
                let inner = try parseList(stop: "}")
                if i < chars.count, chars[i] == "}" { i += 1 }
                return inner
            }
            return [try parseAtomOrCommand()]
        }

        mutating func parseRawGroup() throws -> String {
            skipSpace()
            guard i < chars.count, chars[i] == "{" else { return "" }
            i += 1
            var s = ""
            var depth = 1
            while i < chars.count, depth > 0 {
                if chars[i] == "{" { depth += 1 }
                if chars[i] == "}" { depth -= 1; if depth == 0 { i += 1; break } }
                s.append(chars[i]); i += 1
            }
            return s
        }

        mutating func parseDelim() throws -> String {
            skipSpace()
            guard i < chars.count else { return "." }
            if chars[i] == "\\" {
                i += 1
                var name = ""
                if i < chars.count, !chars[i].isLetter {
                    let c = chars[i]; i += 1; return String(c)
                }
                while i < chars.count, chars[i].isLetter { name.append(chars[i]); i += 1 }
                return symbols[name] ?? name
            }
            let c = chars[i]; i += 1
            return c == "." ? "" : String(c)
        }

        func attach(_ node: Noad, sub: [Noad]?, sup: [Noad]?) -> Noad {
            switch node {
            case .atom(var a):
                a.sub = sub; a.sup = sup
                return .atom(a)
            default:
                return .atom(Atom(cls: .ord, text: "", upright: true, sub: sub, sup: sup, limits: false))
            }
        }

        func atom(for c: Character) -> Atom {
            if c.isNumber || c == "." {
                return Atom(cls: .ord, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            }
            if c.isLetter {
                return Atom(cls: .ord, text: mathItalic(c), upright: false, sub: nil, sup: nil, limits: false)
            }
            switch c {
            case "+", "-", "*", "/":
                return Atom(cls: .bin, text: String(c == "*" ? "∗" : c), upright: true, sub: nil, sup: nil, limits: false)
            case "=", "<", ">":
                return Atom(cls: .rel, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            case "(", "[":
                return Atom(cls: .open, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            case ")", "]":
                return Atom(cls: .close, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            case ",", ";":
                return Atom(cls: .punct, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            case "|":
                return Atom(cls: .ord, text: "|", upright: true, sub: nil, sup: nil, limits: false)
            default:
                return Atom(cls: .ord, text: String(c), upright: true, sub: nil, sup: nil, limits: false)
            }
        }

        mutating func skipSpace() {
            while i < chars.count, chars[i].isWhitespace || chars[i] == "\n" { i += 1 }
        }

        func peekRowBreak() -> Bool {
            i + 1 < chars.count && chars[i] == "\\" && chars[i + 1] == "\\"
        }

        func peek(_ s: String) -> Bool {
            let arr = Array(s)
            guard i + arr.count <= chars.count else { return false }
            return Array(chars[i..<(i + arr.count)]) == arr
        }

        func peekCommand(_ name: String) -> Bool {
            peek("\\" + name)
        }

        mutating func readCommandName() -> String {
            if i < chars.count, chars[i] == "\\" { i += 1 }
            var name = ""
            while i < chars.count, chars[i].isLetter { name.append(chars[i]); i += 1 }
            return name
        }

        func startsEnd() -> Bool {
            peek("\\end")
        }

        mutating func consumeEnd(expected: String) throws {
            _ = readCommandName()
            let name = try parseRawGroup()
            guard name == expected else {
                throw ParseError.message("\\end{\(name)} does not match \\begin{\(expected)}")
            }
        }
    }
}

private func mathItalic(_ c: Character) -> String {
    guard let s = c.unicodeScalars.first else { return String(c) }
    let v = s.value
    if (0x41...0x5A).contains(v) {
        return String(Unicode.Scalar(0x1D434 + (v - 0x41))!)
    }
    if (0x61...0x7A).contains(v) {
        if v == 0x68 { return "ℎ" }
        return String(Unicode.Scalar(0x1D44E + (v - 0x61))!)
    }
    return String(c)
}

private func uprightify(_ nodes: [Noad], upright: Bool, bold: Bool) -> [Noad] {
    nodes.map { n in
        switch n {
        case .atom(var a):
            if a.text.count == 1, let c = a.text.first, c.isLetter || (c.unicodeScalars.first.map { (0x1D434...0x1D467).contains($0.value) || (0x1D44E...0x1D467).contains($0.value) } ?? false) {
                a.text = unitalic(a.text)
            } else {
                a.text = unitalic(a.text)
            }
            a.upright = upright
            if bold { a.cls = .ord }
            if let sub = a.sub { a.sub = uprightify(sub, upright: upright, bold: bold) }
            if let sup = a.sup { a.sup = uprightify(sup, upright: upright, bold: bold) }
            return .atom(a)
        case .list(let xs):
            return .list(uprightify(xs, upright: upright, bold: bold))
        default:
            return n
        }
    }
}

private func unitalic(_ s: String) -> String {
    String(s.unicodeScalars.map { sc -> Character in
        let v = sc.value
        if (0x1D434...0x1D44D).contains(v) { return Character(Unicode.Scalar(0x41 + (v - 0x1D434))!) }
        if (0x1D44E...0x1D467).contains(v) { return Character(Unicode.Scalar(0x61 + (v - 0x1D44E))!) }
        if v == 0x210E { return "h" }
        return Character(sc)
    })
}

private func splitArrow(_ raw: String) -> [String] {
    var parts: [String] = []
    var cur = ""
    var inQuote = false
    for c in raw {
        if c == "\"" { inQuote.toggle(); cur.append(c); continue }
        if c == "," && !inQuote { parts.append(cur); cur = ""; continue }
        cur.append(c)
    }
    if !cur.isEmpty { parts.append(cur) }
    return parts
}

private func symbolClass(_ name: String) -> MathClass {
    switch name {
    case "sum", "int", "prod", "oint", "lim": return .op
    case "leq", "geq", "neq", "approx", "equiv", "to", "rightarrow", "leftarrow", "Rightarrow": return .rel
    case "times", "cdot", "pm", "mp": return .bin
    default: return .ord
    }
}

private let operators: [String: String] = [
    "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln",
    "exp": "exp", "lim": "lim", "max": "max", "min": "min", "det": "det",
    "dim": "dim", "ker": "ker", "arg": "arg",
]

private let symbols: [String: String] = [
    "alpha": "𝛼", "beta": "𝛽", "gamma": "𝛾", "delta": "𝛿", "epsilon": "𝜀",
    "zeta": "𝜁", "eta": "𝜂", "theta": "𝜃", "iota": "𝜄", "kappa": "𝜅",
    "lambda": "𝜆", "mu": "𝜇", "nu": "𝜈", "xi": "𝜉", "pi": "𝜋", "rho": "𝜌",
    "sigma": "𝜎", "tau": "𝜏", "upsilon": "𝜐", "phi": "𝜑", "chi": "𝜒",
    "psi": "𝜓", "omega": "𝜔",
    "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Xi": "Ξ",
    "Pi": "Π", "Sigma": "Σ", "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
    "times": "×", "cdot": "⋅", "leq": "≤", "geq": "≥", "neq": "≠",
    "pm": "±", "mp": "∓", "infty": "∞", "partial": "𝜕", "nabla": "∇",
    "sum": "∑", "int": "∫", "prod": "∏", "oint": "∮",
    "rightarrow": "→", "leftarrow": "←", "Rightarrow": "⇒", "to": "→",
    "uparrow": "↑", "downarrow": "↓", "Uparrow": "⇑", "Downarrow": "⇓",
    "approx": "≈", "equiv": "≡", "subset": "⊂", "supset": "⊃",
    "in": "∈", "notin": "∉", "cup": "∪", "cap": "∩",
    "ldots": "…", "cdots": "⋯", "dots": "…",
    "langle": "⟨", "rangle": "⟩",
]
