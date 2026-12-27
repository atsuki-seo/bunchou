import Foundation

public enum PictureParseError: Error, CustomStringConvertible {
    case unexpected(String)
    public var description: String {
        switch self {
        case .unexpected(let msg): return msg
        }
    }
}

public enum PictureParse {
    public static func parsePictureSource(_ source: String) throws -> PicturePicture {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return PicturePicture(body: [])
        }
        var parser = Parser(chars: Array(trimmed))
        var elements: [PictureElement] = []
        while parser.i < parser.chars.count {
            parser.skipSpace()
            if parser.i >= parser.chars.count { break }
            elements.append(try parser.parseElement())
        }
        return PicturePicture(body: elements)
    }

    struct Parser {
        var chars: [Character]
        var i = 0

        mutating func skipSpace() {
            while i < chars.count, chars[i].isWhitespace { i += 1 }
        }

        mutating func parseElement() throws -> PictureElement {
            if peekCommand("begin") {
                return try parseBeginEnvironment()
            }
            if peekCommand("node") {
                return try parseNode(coordinate: false)
            }
            if peekCommand("coordinate") {
                return try parseNode(coordinate: true)
            }
            if peekCommand("matrix") {
                return try parseMatrix()
            }
            if peekCommand("foreach") {
                return try parseForeach()
            }
            if peekCommand("draw") || peekCommand("path") {
                return try .path(parseDrawPath(action: .draw))
            }
            if peekCommand("fill") {
                return try .path(parseDrawPath(action: .fill))
            }
            throw PictureParseError.unexpected("unsupported picture command at \(i)")
        }

        mutating func parseBeginEnvironment() throws -> PictureElement {
            try consumeCommand("begin")
            let env = try parseBraceGroup()
            guard env == "scope" else {
                throw PictureParseError.unexpected("only scope environment is supported, got \(env)")
            }
            let transforms = try parseOptionalBracketOptions()
            var children: [PictureElement] = []
            while i < chars.count {
                skipSpace()
                if peekCommand("end") {
                    try consumeCommand("end")
                    let endEnv = try parseBraceGroup()
                    guard endEnv == "scope" else {
                        throw PictureParseError.unexpected("expected \\end{scope}")
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == ";" { i += 1 }
                    return .scope(ScopeSpec(transforms: transforms, children: children))
                }
                children.append(try parseElement())
            }
            throw PictureParseError.unexpected("unclosed scope")
        }

        mutating func parseForeach() throws -> PictureElement {
            try consumeCommand("foreach")
            skipSpace()
            guard i < chars.count, chars[i] == "\\" else {
                throw PictureParseError.unexpected("foreach variable")
            }
            i += 1
            let varStart = i
            while i < chars.count, chars[i].isLetter { i += 1 }
            let variable = String(chars[varStart..<i])
            skipSpace()
            guard peek("in") else { throw PictureParseError.unexpected("foreach missing in") }
            i += 2
            skipSpace()
            let listRaw = try parseBraceGroup()
            let values = parseForeachList(listRaw)
            let bodyText = try parseBraceGroup()
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .foreach(ForeachSpec(variable: variable, values: values, bodySource: bodyText))
        }

        func parseForeachList(_ raw: String) -> [String] {
            let items = raw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
            var out: [String] = []
            var i = 0
            while i < items.count {
                if i + 2 < items.count, items[i + 1] == "..." {
                    if let a = Int(items[i]), let b = Int(items[i + 2]) {
                        if a <= b { for n in a...b { out.append(String(n)) } }
                        else { for n in stride(from: a, through: b, by: -1) { out.append(String(n)) } }
                        i += 3
                        continue
                    }
                }
                out.append(items[i])
                i += 1
            }
            return out
        }

        mutating func parseMatrix() throws -> PictureElement {
            try consumeCommand("matrix")
            _ = try parseOptionalBracketOptions()
            let body = try parseBraceGroup()
            let rows = splitMatrixRows(body).map { row in
                row.split(separator: "&", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            }.filter { !$0.isEmpty }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            skipSpace()
            return .matrix(MatrixOfNodesSpec(rows: rows))
        }

        func splitMatrixRows(_ body: String) -> [String] {
            var rows: [String] = []
            var row = ""
            let cs = Array(body)
            var j = 0
            while j < cs.count {
                if cs[j] == "\\", j + 1 < cs.count, cs[j + 1] == "\\" {
                    rows.append(row)
                    row = ""
                    j += 2
                    continue
                }
                row.append(cs[j])
                j += 1
            }
            if !row.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                rows.append(row)
            }
            return rows
        }

        mutating func parseNode(coordinate: Bool) throws -> PictureElement {
            if coordinate { try consumeCommand("coordinate") }
            else { try consumeCommand("node") }
            _ = try parseOptionalBracketOptions()
            var name: String?
            if i < chars.count, chars[i] == "(" {
                name = try parseParenName()
            }
            skipSpace()
            guard peek("at") else {
                throw PictureParseError.unexpected("expected 'at' in node")
            }
            i += 2
            skipSpace()
            let at = try parseCoordinate()
            let text = coordinate ? "" : try parseBraceGroup()
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .node(id: name, at: at, text: text)
        }

        mutating func parseParenName() throws -> String {
            guard chars[i] == "(" else { throw PictureParseError.unexpected("expected '('") }
            i += 1
            let start = i
            while i < chars.count, chars[i] != ")" { i += 1 }
            let name = String(chars[start..<i])
            if i < chars.count, chars[i] == ")" { i += 1 }
            skipSpace()
            return name
        }

        mutating func parseBraceGroup() throws -> String {
            skipSpace()
            guard i < chars.count, chars[i] == "{" else {
                throw PictureParseError.unexpected("expected '{' at \(i)")
            }
            i += 1
            var depth = 1
            let start = i
            while i < chars.count, depth > 0 {
                if chars[i] == "{" { depth += 1 }
                if chars[i] == "}" { depth -= 1; if depth == 0 { break } }
                i += 1
            }
            let inner = String(chars[start..<i])
            if i < chars.count, chars[i] == "}" { i += 1 }
            skipSpace()
            return inner
        }

        mutating func parseOptionalBracketOptions() throws -> [PictureTransform] {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return [] }
            i += 1
            var out: [PictureTransform] = []
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                let keyStart = i
                while i < chars.count, chars[i].isLetter { i += 1 }
                let key = String(chars[keyStart..<i])
                guard i < chars.count, chars[i] == "=" else { break }
                i += 1
                let (value, unit) = try parseDimensionValue()
                switch key {
                case "xshift": out.append(.xShift(value, unit))
                case "yshift": out.append(.yShift(value, unit))
                case "rotate": out.append(.rotate(degrees: value))
                case "scale": out.append(.scale(x: value, y: value))
                case "xscale": out.append(.scale(x: value, y: 1))
                case "yscale": out.append(.scale(x: 1, y: value))
                default: break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return out
        }

        mutating func parseDimensionValue() throws -> (Double, LengthUnit) {
            skipSpace()
            let n = try parseNumber()
            skipSpace()
            if peek("cm") { i += 2; return (n, .centimeter) }
            if peek("mm") { i += 2; return (n, .millimeter) }
            if peek("pt") { i += 2; return (n, .point) }
            if peek("in") { i += 2; return (n, .inch) }
            return (n, .centimeter)
        }

        func peekCommand(_ name: String) -> Bool {
            guard i < chars.count, chars[i] == "\\" else { return false }
            let start = i + 1
            let end = start + name.count
            guard end <= chars.count else { return false }
            let slice = String(chars[start..<end])
            guard slice == name else { return false }
            if end < chars.count, chars[end].isLetter { return false }
            return true
        }

        mutating func consumeCommand(_ name: String) throws {
            guard peekCommand(name) else {
                throw PictureParseError.unexpected("expected \\\(name)")
            }
            i += 1 + name.count
            skipSpace()
        }

        mutating func parseDrawPath(action: PathAction) throws -> PathSpec {
            if action == .draw { try consumeCommand("draw") }
            else if action == .fill { try consumeCommand("fill") }
            let pathOpts = try parsePathBracketOptions()
            var segments: [PathSegment] = []
            while i < chars.count {
                skipSpace()
                if i >= chars.count { break }
                if chars[i] == ";" { i += 1; break }
                if chars[i] == "\\" { break }
                segments.append(try parsePathSegment())
            }
            return PathSpec(
                action: action,
                segments: segments,
                arrowStart: pathOpts.arrowStart,
                arrowEnd: pathOpts.arrowEnd
            )
        }

        struct PathDrawOptions {
            var arrowStart: ArrowTipKind?
            var arrowEnd: ArrowTipKind?
        }

        mutating func parsePathBracketOptions() throws -> PathDrawOptions {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return PathDrawOptions() }
            i += 1
            var opts = PathDrawOptions()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("<->") {
                    i += 3
                    opts.arrowStart = opts.arrowStart ?? .default
                    opts.arrowEnd = opts.arrowEnd ?? .default
                    continue
                }
                if peek("->") {
                    i += 2
                    opts.arrowEnd = opts.arrowEnd ?? .default
                    continue
                }
                if peek("<-") {
                    i += 2
                    opts.arrowStart = opts.arrowStart ?? .default
                    continue
                }
                if let pair = parseArrowTipPair() {
                    if let start = pair.0 { opts.arrowStart = start }
                    if let end = pair.1 { opts.arrowEnd = end }
                    continue
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return opts
        }

        mutating func parseArrowTipPair() -> (ArrowTipKind?, ArrowTipKind?)? {
            let start = i
            var token = ""
            while i < chars.count, chars[i].isLetter || chars[i] == "-" { i += 1 }
            token = String(chars[start..<i])
            guard !token.isEmpty, token.contains("-") else {
                i = start
                return nil
            }
            let parts = token.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2 else {
                i = start
                return nil
            }
            return (arrowTipName(parts[0]), arrowTipName(parts[1]))
        }

        func arrowTipName(_ raw: String) -> ArrowTipKind? {
            if raw.isEmpty { return nil }
            switch raw {
            case "stealth": return .stealth
            case "latex": return .latex
            case "Triangle", "triangle": return .triangle
            default: return .default
            }
        }

        mutating func parsePathSegment() throws -> PathSegment {
            skipSpace()
            if peek("++") {
                i += 2
                skipSpace()
                let coord = try parseCoordinate()
                return .relativeLine(coord)
            }
            if peek("--") {
                i += 2
                skipSpace()
                if peek("cycle") {
                    i += "cycle".count
                    return .close
                }
                if peek("++") {
                    i += 2
                    skipSpace()
                    return .relativeLine(try parseCoordinate())
                }
                let coord = try parseCoordinate()
                return .line(coord)
            }
            if i < chars.count, chars[i] == "h" {
                i += 1
                let v = try parseNumber()
                return .horizontal(v, unit: .centimeter)
            }
            if i < chars.count, chars[i] == "v" {
                i += 1
                let v = try parseNumber()
                return .vertical(v, unit: .centimeter)
            }
            if peek("-|") {
                i += 2
                skipSpace()
                let c = try parseCoordinate()
                return .orthoCorner(c, .horizontalFirst)
            }
            if peek("|-") {
                i += 2
                skipSpace()
                let c = try parseCoordinate()
                return .orthoCorner(c, .verticalFirst)
            }
            if peek("cycle") {
                i += "cycle".count
                return .close
            }
            if peek("rectangle") {
                i += "rectangle".count
                skipSpace()
                return .rectangle(try parseCoordinate())
            }
            let coord = try parseCoordinate()
            return .move(coord)
        }

        func peek(_ s: String) -> Bool {
            guard i + s.count <= chars.count else { return false }
            return String(chars[i..<(i + s.count)]) == s
        }

        mutating func parseCoordinate() throws -> Coordinate {
            skipSpace()
            guard i < chars.count, chars[i] == "(" else {
                throw PictureParseError.unexpected("expected '(' at \(i)")
            }
            i += 1
            skipSpace()
            let first = try parseNumber()
            skipSpace()
            if i < chars.count, chars[i] == ":" {
                i += 1
                skipSpace()
                let radius = try parseNumber()
                skipSpace()
                guard i < chars.count, chars[i] == ")" else {
                    throw PictureParseError.unexpected("expected ')' in polar coordinate")
                }
                i += 1
                skipSpace()
                let unit = try parseOptionalUnit(fallback: .centimeter)
                return .polar(angleDegrees: first, radius: radius, radiusUnit: unit)
            }
            guard i < chars.count, chars[i] == "," else {
                throw PictureParseError.unexpected("expected ',' in coordinate")
            }
            i += 1
            skipSpace()
            let y = try parseNumber()
            skipSpace()
            guard i < chars.count, chars[i] == ")" else {
                throw PictureParseError.unexpected("expected ')' in coordinate")
            }
            i += 1
            skipSpace()
            let unit = try parseOptionalUnit(fallback: .centimeter)
            return .cartesian(x: first, y: y, unit: unit)
        }

        mutating func parseOptionalUnit(fallback: LengthUnit) throws -> LengthUnit {
            if peek("cm") { i += 2; return .centimeter }
            if peek("mm") { i += 2; return .millimeter }
            if peek("in") { i += 2; return .inch }
            if peek("pt") { i += 2; return .point }
            return fallback
        }

        mutating func parseNumber() throws -> Double {
            skipSpace()
            let start = i
            if i < chars.count, (chars[i] == "-" || chars[i] == "+") { i += 1 }
            while i < chars.count, chars[i].isNumber || chars[i] == "." { i += 1 }
            guard i > start, let v = Double(String(chars[start..<i])) else {
                throw PictureParseError.unexpected("bad number at \(start)")
            }
            return v
        }
    }
}