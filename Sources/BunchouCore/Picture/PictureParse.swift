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
    public static func parsePathSegmentsSource(_ source: String) throws -> [PathSegment] {
        var parser = Parser(chars: Array(source.trimmingCharacters(in: .whitespaces)))
        var segments: [PathSegment] = []
        while parser.i < parser.chars.count {
            parser.skipSpace()
            if parser.i >= parser.chars.count { break }
            segments.append(try parser.parsePathSegment())
        }
        return segments
    }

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
            if peekCommand("filldraw") {
                return try .path(parseDrawPath(action: .fillDraw))
            }
            if peekCommand("clip") {
                return try .path(parseDrawPath(action: .clip))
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
            var variables = [String(chars[varStart..<i])]
            skipSpace()
            if i < chars.count, chars[i] == "/" {
                i += 1
                skipSpace()
                if i < chars.count, chars[i] == "\\" { i += 1 }
                guard i < chars.count, chars[i].isLetter else {
                    throw PictureParseError.unexpected("foreach second variable")
                }
                let v2Start = i
                while i < chars.count, chars[i].isLetter { i += 1 }
                variables.append(String(chars[v2Start..<i]))
                skipSpace()
            }
            guard peek("in") else { throw PictureParseError.unexpected("foreach missing in") }
            i += 2
            skipSpace()
            let listRaw = try parseBraceGroup()
            let rows = parseForeachRows(listRaw, arity: variables.count)
            let bodyText = try parseBraceGroup()
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .foreach(ForeachSpec(variables: variables, rows: rows, bodySource: bodyText))
        }

        func parseForeachRows(_ raw: String, arity: Int) -> [[String]] {
            let items = raw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
            var out: [[String]] = []
            var i = 0
            while i < items.count {
                if arity == 1, i + 2 < items.count, items[i + 1] == "..." {
                    if let a = Int(items[i]), let b = Int(items[i + 2]) {
                        if a <= b { for n in a...b { out.append([String(n)]) } }
                        else { for n in stride(from: a, through: b, by: -1) { out.append([String(n)]) } }
                        i += 3
                        continue
                    }
                }
                let parts = items[i].split(separator: "/", omittingEmptySubsequences: false).map {
                    String($0).trimmingCharacters(in: .whitespaces)
                }
                if parts.count == arity {
                    out.append(parts)
                } else if arity == 1 {
                    out.append([items[i]])
                }
                i += 1
            }
            return out
        }

        mutating func parseMatrix() throws -> PictureElement {
            try consumeCommand("matrix")
            let spacing = try parseMatrixBracketOptions()
            let body = try parseBraceGroup()
            let rows = splitMatrixRows(body).map { row in
                row.split(separator: "&", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            }.filter { !$0.isEmpty }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            skipSpace()
            return .matrix(MatrixOfNodesSpec(rows: rows, columnSepCm: spacing.columnSepCm, rowSepCm: spacing.rowSepCm))
        }

        struct MatrixBracketSpacing {
            var columnSepCm: Double?
            var rowSepCm: Double?
        }

        mutating func parseMatrixBracketOptions() throws -> MatrixBracketSpacing {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return MatrixBracketSpacing() }
            i += 1
            var spacing = MatrixBracketSpacing()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                i += 1
                let (value, unit) = try parseDimensionValue()
                let cm = unit.toCentimeters(value)
                switch key {
                case "column sep": spacing.columnSepCm = cm
                case "row sep": spacing.rowSepCm = cm
                default: break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return spacing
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

        mutating func parseAttachedNodeSegment() throws -> PathSegment {
            let coordinateOnly = try consumePathNodeKeyword()
            let style = try parseAttachedNodeBracketOptions()
            let text = coordinateOnly ? "" : try parseBraceGroup()
            skipSpace()
            return .attachedNode(AttachedNodeSpec(
                pos: style.pos,
                text: text,
                innerSepCm: style.innerSepCm,
                outerSepCm: style.outerSepCm,
                minimumSizeCm: style.minimumSizeCm,
                textAlign: style.textAlign,
                anchor: style.anchor
            ))
        }

        struct AttachedNodeBracketStyle {
            var pos: Double = 0.5
            var innerSepCm: Double = 0
            var outerSepCm: Double = 0
            var minimumSizeCm: Double?
            var textAlign: NodeTextAlign = .center
            var anchor: NodeAnchor = .center
        }

        mutating func parseAttachedNodeBracketOptions() throws -> AttachedNodeBracketStyle {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return AttachedNodeBracketStyle() }
            i += 1
            var style = AttachedNodeBracketStyle()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if i < chars.count, chars[i] == "]" { break }
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key.isEmpty { break }
                if key == "midway" {
                    style.pos = 0.5
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "pos" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.pos = try parseNumber()
                } else if key == "align" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.textAlign = NodeTextAlign(rawValue: word) ?? .center
                } else if key == "anchor" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.anchor = parseCompassAnchorValue()
                } else if !key.isEmpty {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    let (value, unit) = try parseDimensionValue()
                    let cm = unit.toCentimeters(value)
                    switch key {
                    case "inner sep": style.innerSepCm = cm
                    case "outer sep": style.outerSepCm = cm
                    case "minimum size": style.minimumSizeCm = cm
                    default: break
                    }
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return style
        }

        mutating func parseNode(coordinate: Bool) throws -> PictureElement {
            if coordinate { try consumeCommand("coordinate") }
            else { try consumeCommand("node") }
            let style = try parseNodeBracketOptions()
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
            var spec = NodeSpec(at: at, text: text, innerSepCm: style.innerSepCm, outerSepCm: style.outerSepCm)
            spec.id = name
            spec.minimumSizeCm = style.minimumSizeCm
            spec.textAlign = style.textAlign
            spec.draw = style.draw
            spec.shape = style.shape
            spec.anchor = style.anchor
            return .node(spec)
        }

        mutating func parseCompassAnchorValue() -> NodeAnchor {
            skipSpace()
            var words: [String] = []
            while i < chars.count, chars[i] != ",", chars[i] != "]" {
                if chars[i].isWhitespace {
                    i += 1
                    continue
                }
                let start = i
                while i < chars.count, chars[i].isLetter || chars[i] == "_" {
                    i += 1
                }
                if i > start {
                    words.append(String(chars[start..<i]))
                } else {
                    break
                }
            }
            return NodeAnchor.fromCompassPhrase(words.joined(separator: " "))
        }

        struct NodeBracketStyle {
            var innerSepCm: Double = 0
            var outerSepCm: Double = 0
            var minimumSizeCm: Double?
            var textAlign: NodeTextAlign = .center
            var draw: Bool = false
            var shape: NodeShapeKind = .rectangle
            var anchor: NodeAnchor = .center
        }

        mutating func parseNodeBracketOptions() throws -> NodeBracketStyle {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return NodeBracketStyle() }
            i += 1
            var style = NodeBracketStyle()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key == "draw" {
                    style.draw = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "shape" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.shape = NodeShapeKind(rawValue: word) ?? .rectangle
                } else if let bareShape = NodeShapeKind(rawValue: key) {
                    style.shape = bareShape
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "align" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.textAlign = NodeTextAlign(rawValue: word) ?? .center
                } else if key == "anchor" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.anchor = parseCompassAnchorValue()
                } else {
                    guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    let (value, unit) = try parseDimensionValue()
                    let cm = unit.toCentimeters(value)
                    switch key {
                    case "inner sep": style.innerSepCm = cm
                    case "outer sep": style.outerSepCm = cm
                    case "minimum size": style.minimumSizeCm = cm
                    default: break
                    }
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return style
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

        func peekBareKeyword(_ name: String) -> Bool {
            guard peek(name) else { return false }
            let end = i + name.count
            if end < chars.count, chars[end].isLetter { return false }
            return true
        }

        func peekPathNode() -> Bool {
            peekCommand("node") || peekCommand("coordinate")
                || peekBareKeyword("node") || peekBareKeyword("coordinate")
        }

        mutating func consumePathNodeKeyword() throws -> Bool {
            if peekCommand("coordinate") {
                try consumeCommand("coordinate")
                return true
            }
            if peekCommand("node") {
                try consumeCommand("node")
                return false
            }
            if peekBareKeyword("coordinate") {
                i += "coordinate".count
                skipSpace()
                return true
            }
            if peekBareKeyword("node") {
                i += "node".count
                skipSpace()
                return false
            }
            throw PictureParseError.unexpected("expected node")
        }

        mutating func consumeCommand(_ name: String) throws {
            guard peekCommand(name) else {
                throw PictureParseError.unexpected("expected \\\(name)")
            }
            i += 1 + name.count
            skipSpace()
        }

        mutating func parseDrawPath(action: PathAction) throws -> PathSpec {
            switch action {
            case .draw: try consumeCommand("draw")
            case .fill: try consumeCommand("fill")
            case .fillDraw: try consumeCommand("filldraw")
            case .clip: try consumeCommand("clip")
            default: break
            }
            let pathOpts = try parsePathBracketOptions()
            var segments: [PathSegment] = []
            while i < chars.count {
                skipSpace()
                if i >= chars.count { break }
                if chars[i] == ";" { i += 1; break }
                if chars[i] == "\\" { break }
                if peekPathNode() {
                    segments.append(try parseAttachedNodeSegment())
                    continue
                }
                segments.append(try parsePathSegment())
                while peekPathNode() {
                    segments.append(try parseAttachedNodeSegment())
                }
            }
            return PathSpec(
                action: action,
                segments: segments,
                arrowStart: pathOpts.arrowStart,
                arrowEnd: pathOpts.arrowEnd,
                dashed: pathOpts.dashed,
                shortenCm: pathOpts.shortenCm
            )
        }

        struct PathDrawOptions {
            var arrowStart: ArrowTipKind?
            var arrowEnd: ArrowTipKind?
            var dashed: Bool = false
            var shortenCm: Double?
        }

        mutating func parsePathBracketOptions() throws -> PathDrawOptions {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return PathDrawOptions() }
            i += 1
            var opts = PathDrawOptions()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("dashed") {
                    i += 6
                    opts.dashed = true
                    continue
                }
                if peek("shorten") {
                    i += 7
                    skipSpace()
                    if i < chars.count, chars[i] == ">" { i += 1 }
                    if i < chars.count, chars[i] == "=" { i += 1 }
                    skipSpace()
                    let (value, unit) = try parseDimensionValue()
                    opts.shortenCm = unit.toCentimeters(value)
                    continue
                }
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
                if let tip = consumeNamedTipArrow() {
                    if tip.0 { opts.arrowStart = tip.1 }
                    else { opts.arrowEnd = tip.1 }
                    continue
                }
                let stuck = i
                while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                if i == stuck, i < chars.count { i += 1 }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return opts
        }

        mutating func consumeNamedTipArrow() -> (Bool, ArrowTipKind)? {
            let names = ["hooks", "hook", "latex", "stealth", "triangle", "Bracket", "bracket", "To", "to", "Barrett", "barrett", "Triangle"]
            for name in names {
                if peek("\(name)->") {
                    i += name.count + 2
                    if let kind = arrowTipName(name) { return (false, kind) }
                }
                if peek("<-\(name)") {
                    i += 2 + name.count
                    if let kind = arrowTipName(name) { return (true, kind) }
                }
            }
            return nil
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
            case "Hooks", "hooks": return .hooks
            case "Hook", "hook": return .hook
            case "To", "to": return .to
            case "Barrett", "barrett": return .barrett
            case "Bracket", "bracket": return .bracket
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
            if peek("+") {
                i += 1
                skipSpace()
                let coord = try parseCoordinate()
                return .relativeLinePlus(coord)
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
                if peek("+") {
                    i += 1
                    skipSpace()
                    return .relativeLinePlus(try parseCoordinate())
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
            if peek("grid") {
                i += 4
                skipSpace()
                return .grid(try parseCoordinate())
            }
            if peek("plot") {
                i += 4
                skipSpace()
                let plotSpec = try parsePlotSpec()
                return .plot(plotSpec)
            }
            if peek("arc") {
                i += 3
                skipSpace()
                guard i < chars.count, chars[i] == "(" else {
                    throw PictureParseError.unexpected("expected '(' after arc")
                }
                i += 1
                let start = try parseNumber()
                skipSpace()
                guard i < chars.count, chars[i] == ":" else {
                    throw PictureParseError.unexpected("arc missing start:end")
                }
                i += 1
                skipSpace()
                let end = try parseNumber()
                skipSpace()
                guard i < chars.count, chars[i] == ":" else {
                    throw PictureParseError.unexpected("arc missing radius")
                }
                i += 1
                skipSpace()
                let radius = try parseNumber()
                skipSpace()
                var unit = try parseOptionalUnit(fallback: .centimeter)
                var yRadius: Double?
                if peek("and") {
                    i += 3
                    skipSpace()
                    yRadius = try parseNumber()
                    skipSpace()
                    unit = try parseOptionalUnit(fallback: unit)
                }
                skipSpace()
                if i < chars.count, chars[i] == ")" { i += 1 }
                skipSpace()
                return .arc(startDegrees: start, endDegrees: end, radius: radius, radiusUnit: unit, yRadius: yRadius)
            }
            if peek("circle") {
                i += "circle".count
                skipSpace()
                guard i < chars.count, chars[i] == "(" else {
                    throw PictureParseError.unexpected("expected '(' after circle")
                }
                i += 1
                let r = try parseNumber()
                skipSpace()
                if i < chars.count, chars[i] == ")" { i += 1 }
                skipSpace()
                let unit = try parseOptionalUnit(fallback: .centimeter)
                return .circle(radius: r, unit: unit)
            }
            if peek("..") {
                i += 2
                skipSpace()
                guard peek("controls") else {
                    throw PictureParseError.unexpected("expected controls after ..")
                }
                i += "controls".count
                skipSpace()
                let c1 = try parseCoordinate()
                skipSpace()
                var c2: Coordinate?
                if peek("and") {
                    i += 3
                    skipSpace()
                    c2 = try parseCoordinate()
                    skipSpace()
                }
                guard peek("..") else {
                    throw PictureParseError.unexpected("expected .. before curve end")
                }
                i += 2
                skipSpace()
                let end = try parseCoordinate()
                if let c2 {
                    return .cubicBezier(control1: c1, control2: c2, end: end)
                }
                return .quadraticBezier(control: c1, end: end)
            }
            let coord = try parseCoordinate()
            return .move(coord)
        }

        func peek(_ s: String) -> Bool {
            guard i + s.count <= chars.count else { return false }
            return String(chars[i..<(i + s.count)]) == s
        }

        mutating func parsePlotSpec() throws -> PlotSpec {
            skipSpace()
            var domainStart = 0.0
            var domainEnd = 1.0
            var samples = 25
            if i < chars.count, chars[i] == "[" {
                i += 1
                while i < chars.count, chars[i] != "]" {
                    skipSpace()
                    var key = ""
                    while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                        key.append(chars[i])
                        i += 1
                    }
                    key = key.trimmingCharacters(in: .whitespaces)
                    guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    if key == "domain" {
                        let a = try parseNumber()
                        skipSpace()
                        guard i < chars.count, chars[i] == ":" else {
                            throw PictureParseError.unexpected("plot domain needs colon")
                        }
                        i += 1
                        let b = try parseNumber()
                        domainStart = a
                        domainEnd = b
                    } else if key == "samples" {
                        samples = Int(try parseNumber())
                    } else {
                        _ = try parseNumber()
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
                skipSpace()
            }
            guard i < chars.count, chars[i] == "(" else {
                throw PictureParseError.unexpected("plot coordinate")
            }
            let start = i
            var depth = 0
            while i < chars.count {
                if chars[i] == "(" { depth += 1 }
                if chars[i] == ")" {
                    depth -= 1
                    if depth == 0 {
                        i += 1
                        break
                    }
                }
                i += 1
            }
            let inner = String(chars[start..<i]).lowercased()
            let kind: PlotCurveKind = inner.contains("sin") ? .sin : .identity
            return PlotSpec(domainStart: domainStart, domainEnd: domainEnd, samples: samples, kind: kind)
        }

        mutating func finishCalcCoordinateSuffix() {
            skipSpace()
            if i < chars.count, chars[i] == "$" { i += 1 }
            skipSpace()
            if i < chars.count, chars[i] == ")" { i += 1 }
            skipSpace()
        }

        mutating func parseCoordinate() throws -> Coordinate {
            skipSpace()
            if peek("($") {
                i += 2
                skipSpace()
                if i < chars.count, chars[i] == "!" {
                    i += 1
                    let fraction = try parseNumber()
                    skipSpace()
                    guard i < chars.count, chars[i] == "!" else {
                        throw PictureParseError.unexpected("calc along path missing second !")
                    }
                    i += 1
                    skipSpace()
                    let inner = try parseBraceGroup()
                    finishCalcCoordinateSuffix()
                    return .calcAlongPath(fraction: fraction, pathSource: inner)
                }
                let a = try parseCoordinate()
                skipSpace()
                guard i < chars.count, chars[i] == "!" else {
                    throw PictureParseError.unexpected("calc missing !")
                }
                i += 1
                skipSpace()
                if i < chars.count, chars[i] == "(" {
                    let lineA = try parseCoordinate()
                    skipSpace()
                    guard i < chars.count, chars[i] == "!" else {
                        throw PictureParseError.unexpected("calc projection missing second !")
                    }
                    i += 1
                    skipSpace()
                    let lineB = try parseCoordinate()
                    finishCalcCoordinateSuffix()
                    return .calcProjection(point: a, lineA: lineA, lineB: lineB)
                }
                let fraction = try parseNumber()
                skipSpace()
                guard i < chars.count, chars[i] == "!" else {
                    throw PictureParseError.unexpected("calc blend missing second !")
                }
                i += 1
                skipSpace()
                if i < chars.count, chars[i] == "{" {
                    let inner = try parseBraceGroup()
                    finishCalcCoordinateSuffix()
                    return .calcAlongPath(fraction: fraction, pathSource: inner)
                }
                let b = try parseCoordinate()
                finishCalcCoordinateSuffix()
                return .calcBlend(from: a, to: b, fraction: fraction)
            }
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