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
            if parser.peekCommand("usetikzlibrary") {
                try parser.consumeCommand("usetikzlibrary")
                _ = try parser.parseBraceGroup()
                continue
            }
            if parser.peekCommand("usegdlibrary") {
                try parser.consumeCommand("usegdlibrary")
                _ = try parser.parseBraceGroup()
                continue
            }
            if parser.peekCommand("tikzset") {
                try parser.consumeCommand("tikzset")
                try parser.ingestTikzset(try parser.parseBraceGroup())
                continue
            }
            if parser.peekCommand("begin") {
                parser.skipSpace()
                let save = parser.i
                try parser.consumeCommand("begin")
                let env = try parser.parseBraceGroup()
                if env == "tikzpicture" {
                    try parser.ingestTikzpictureOptions()
                    continue
                }
                parser.i = save
            }
            if parser.peekCommand("end") {
                parser.skipSpace()
                try parser.consumeCommand("end")
                let env = try parser.parseBraceGroup()
                if env == "tikzpicture" { continue }
                throw PictureParseError.unexpected("unsupported end environment \(env)")
            }
            if parser.peekCommand("pgfdeclarepattern") || parser.peekCommand("tikzdeclarepattern") {
                if parser.peekCommand("pgfdeclarepattern") {
                    try parser.consumeCommand("pgfdeclarepattern")
                } else {
                    try parser.consumeCommand("tikzdeclarepattern")
                }
                let body = try parser.parseBraceGroup()
                if let name = Parser.extractDeclarePatternName(body) {
                    elements.append(.declarePattern(DeclarePatternSpec(name: name)))
                }
                continue
            }
            elements.append(try parser.parseElement())
        }
        return PicturePicture(body: elements)
    }

    struct Parser {
        var chars: [Character]
        var i = 0
        var inheritedPathStyles: [String: PathDrawOptions] = [:]
        var pictureMindmap = false
        var pictureGrowDown = true
        var pictureLevelDistanceCm = 1.5
        var pictureSiblingDistanceCm = 1.5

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
            if peekCommand("draw") {
                return try .path(parseDrawPath(action: .draw))
            }
            if peekCommand("path") {
                return try .path(parseDrawPath(action: .pathOnly))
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
            if peekCommand("shade") {
                return try .path(parseDrawPath(action: .shade))
            }
            if peekCommand("shadedraw") {
                return try .path(parseDrawPath(action: .shadeDraw))
            }
            if peekCommand("pattern") {
                return try .path(parseDrawPath(action: .pattern))
            }
            if peekCommand("pic") {
                return try parsePic()
            }
            if peekCommand("spy") {
                return try parseSpy()
            }
            if peekCommand("datavisualization") {
                return try parseDatavisualization()
            }
            if peekCommand("graph") {
                return try parseGraph()
            }
            if peekCommand("tree") {
                return try parseTree()
            }
            if peekCommand("mindmap") {
                return try parseMindmap()
            }
            throw PictureParseError.unexpected("unsupported picture command at \(i)")
        }

        mutating func ingestTikzpictureOptions() throws {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return }
            i += 1
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("mindmap") {
                    i += "mindmap".count
                    pictureMindmap = true
                    pictureLevelDistanceCm = 5.0
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("grow=down") {
                    i += "grow=down".count
                    pictureGrowDown = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("grow=up") {
                    i += "grow=up".count
                    pictureGrowDown = false
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("level distance=") {
                    i += "level distance=".count
                    let (v, u) = try parseDimensionValue()
                    pictureLevelDistanceCm = u.toCentimeters(v)
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("sibling distance=") {
                    i += "sibling distance=".count
                    let (v, u) = try parseDimensionValue()
                    pictureSiblingDistanceCm = u.toCentimeters(v)
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
        }

        mutating func parseBeginEnvironment() throws -> PictureElement {
            try consumeCommand("begin")
            let env = try parseBraceGroup()
            guard env == "scope" else {
                throw PictureParseError.unexpected("only scope environment is supported, got \(env)")
            }
            let scopeOpts = try parseScopeBracketOptions()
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
                    return .scope(
                        ScopeSpec(
                            transforms: scopeOpts.transforms,
                            drawLayer: scopeOpts.drawLayer,
                            localBoundingBox: scopeOpts.localBoundingBox,
                            children: children
                        )
                    )
                }
                children.append(try parseElement())
            }
            throw PictureParseError.unexpected("unclosed scope")
        }

        struct ScopeBracketOptions {
            var transforms: [PictureTransform] = []
            var drawLayer: PictureDrawLayer = .main
            var localBoundingBox: String?
        }

        mutating func parseScopeBracketOptions() throws -> ScopeBracketOptions {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return ScopeBracketOptions() }
            i += 1
            var out = ScopeBracketOptions()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("on background layer") {
                    i += "on background layer".count
                    out.drawLayer = .background
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("on foreground layer") {
                    i += "on foreground layer".count
                    out.drawLayer = .foreground
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("local bounding box") {
                    i += "local bounding box".count
                    skipSpace()
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    var name = ""
                    while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" {
                        name.append(chars[i])
                        i += 1
                    }
                    out.localBoundingBox = name
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                let keyStart = i
                while i < chars.count, chars[i].isLetter { i += 1 }
                let key = String(chars[keyStart..<i])
                guard i < chars.count, chars[i] == "=" else { break }
                i += 1
                let (value, unit) = try parseDimensionValue()
                switch key {
                case "xshift": out.transforms.append(.xShift(value, unit))
                case "yshift": out.transforms.append(.yShift(value, unit))
                case "rotate": out.transforms.append(.rotate(degrees: value))
                case "scale": out.transforms.append(.scale(x: value, y: value))
                case "xscale": out.transforms.append(.scale(x: value, y: 1))
                case "yscale": out.transforms.append(.scale(x: 1, y: value))
                default: break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return out
        }

        mutating func parseSpy() throws -> PictureElement {
            try consumeCommand("spy")
            var mag = 2.0
            var sizeCm = 1.0
            var lensDraw = true
            skipSpace()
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
                    if key == "draw" {
                        lensDraw = true
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    let (value, unit) = try parseDimensionValue()
                    switch key {
                    case "magnification": mag = value
                    case "size": sizeCm = unit.toCentimeters(value)
                    default: break
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            guard peek("on") else { throw PictureParseError.unexpected("spy missing on") }
            i += 2
            skipSpace()
            let onCoord = try parseCoordinate()
            skipSpace()
            guard peek("in") else { throw PictureParseError.unexpected("spy missing in") }
            i += 2
            skipSpace()
            if peekCommand("node") {
                try consumeCommand("node")
            } else if peekBareKeyword("node") {
                i += 4
            } else {
                throw PictureParseError.unexpected("spy missing node")
            }
            let style = try parseNodeBracketOptions()
            skipSpace()
            guard peek("at") else { throw PictureParseError.unexpected("spy node missing at") }
            i += 2
            skipSpace()
            let at = try parseCoordinate()
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            lensDraw = lensDraw || style.draw
            return .spy(SpySpec(on: onCoord, lensAt: at, magnification: mag, sizeCm: sizeCm, lensDraw: lensDraw))
        }

        mutating func parseDatavisualization() throws -> PictureElement {
            try consumeCommand("datavisualization")
            skipSpace()
            var spec = DatavisSpec()
            if i < chars.count, chars[i] == "[" {
                i += 1
                while i < chars.count, chars[i] != "]" {
                    skipSpace()
                    if peek("scientific axes") {
                        i += "scientific axes".count
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as scatter") {
                        i += "visualize as scatter".count
                        spec.styles.append(.scatter)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as line") {
                        i += "visualize as line".count
                        spec.styles.append(.line)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as bar") || peek("visualize as rectangles") {
                        if peek("visualize as rectangles") {
                            i += "visualize as rectangles".count
                        } else {
                            i += "visualize as bar".count
                        }
                        spec.styles.append(.bar)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("x axis") || peek("y axis") {
                        let axis: Character = peek("x axis") ? "x" : "y"
                        i += axis == "x" ? "x axis".count : "y axis".count
                        skipSpace()
                        guard i < chars.count, chars[i] == "=" else { break }
                        i += 1
                        skipSpace()
                        let inner = try parseBraceContent()
                        applyDatavisAxis(axis, inner, into: &spec)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("x=") || peek("y=") {
                        let axis = chars[i]
                        i += 1
                        guard i < chars.count, chars[i] == "=" else { break }
                        i += 1
                        let inner = try parseBraceContent()
                        applyDatavisAxis(axis, inner, into: &spec)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            guard peekBareKeyword("data") else {
                throw PictureParseError.unexpected("datavisualization missing data")
            }
            i += 4
            skipSpace()
            let body = try parseBraceGroup()
            spec.points = parseDatavisDataRows(body)
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .datavis(spec)
        }

        mutating func applyDatavisAxis(_ axis: Character, _ inner: String, into spec: inout DatavisSpec) {
            var minV: Double?
            var maxV: Double?
            var stepV: Double?
            let flat = inner.replacingOccurrences(of: "{", with: ",").replacingOccurrences(of: "}", with: ",")
            for part in flat.split(separator: ",") {
                let s = String(part).trimmingCharacters(in: .whitespaces)
                guard let eq = s.firstIndex(of: "=") else { continue }
                let key = String(s[..<eq]).trimmingCharacters(in: .whitespaces)
                let val = String(s[s.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                guard let v = Double(val) else { continue }
                switch key {
                case "min", "min value": minV = v
                case "max", "max value": maxV = v
                case "step": stepV = v
                default: break
                }
            }
            if axis == "x" {
                if let v = minV { spec.xMin = v }
                if let v = maxV { spec.xMax = v }
                if let v = stepV { spec.xStep = v }
            } else if axis == "y" {
                if let v = minV { spec.yMin = v }
                if let v = maxV { spec.yMax = v }
                if let v = stepV { spec.yStep = v }
            }
        }

        func parseDatavisDataRows(_ body: String) -> [DatavisPoint] {
            var rows: [DatavisPoint] = []
            for line in body.split(whereSeparator: \.isNewline) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix("x") { continue }
                let cols = trimmed.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
                guard cols.count >= 2, let x = Double(cols[0]), let y = Double(cols[1]) else { continue }
                rows.append(DatavisPoint(x: x, y: y))
            }
            return rows
        }

        mutating func parseGraph() throws -> PictureElement {
            try consumeCommand("graph")
            skipSpace()
            var layout: GraphLayoutKind = .chain
            var nodeStyle = GraphNodeStyle()
            if i < chars.count, chars[i] == "[" {
                i += 1
                while i < chars.count, chars[i] != "]" {
                    skipSpace()
                    if peek("layered layout") {
                        i += "layered layout".count
                        layout = .layered
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("simple necklace layout") {
                        i += "simple necklace layout".count
                        layout = .necklace
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("chain") {
                        i += "chain".count
                        layout = .chain
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("nodes=") {
                        i += "nodes=".count
                        let inner = try parseBraceContent()
                        applyGraphNodeStyle(inner, into: &nodeStyle)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("quotes") {
                        i += "quotes".count
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            let body = try parseBraceGroup()
            let edges = PictureGraph.parseGraphBody(body)
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .graph(GraphSpec(layout: layout, nodeStyle: nodeStyle, edges: edges))
        }

        mutating func applyGraphNodeStyle(_ inner: String, into style: inout GraphNodeStyle) {
            for part in inner.split(separator: ",") {
                let t = part.trimmingCharacters(in: .whitespaces)
                switch t {
                case "draw": style.draw = true
                case "fill": style.fill = true
                case "circle": style.shape = .circle
                default: break
                }
            }
        }

        mutating func parseTreeBracketOptions() -> (
            growDown: Bool,
            levelDistanceCm: Double,
            siblingDistanceCm: Double,
            nodeDraw: Bool
        ) {
            var growDown = pictureGrowDown
            var levelDistanceCm = pictureLevelDistanceCm
            var siblingDistanceCm = pictureSiblingDistanceCm
            var nodeDraw = false
            guard i < chars.count, chars[i] == "[" else {
                return (growDown, levelDistanceCm, siblingDistanceCm, nodeDraw)
            }
            i += 1
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("grow=down") {
                    i += "grow=down".count
                    growDown = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("grow=up") {
                    i += "grow=up".count
                    growDown = false
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("level distance=") {
                    i += "level distance=".count
                    if let (v, u) = try? parseDimensionValue() {
                        levelDistanceCm = u.toCentimeters(v)
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("sibling distance=") {
                    i += "sibling distance=".count
                    if let (v, u) = try? parseDimensionValue() {
                        siblingDistanceCm = u.toCentimeters(v)
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("draw") {
                    i += "draw".count
                    nodeDraw = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            return (growDown, levelDistanceCm, siblingDistanceCm, nodeDraw)
        }

        mutating func parseTreeChildBlock() throws -> TreeChildSpec {
            skipSpace()
            guard peekBareKeyword("child") else {
                throw PictureParseError.unexpected("expected child")
            }
            i += "child".count
            skipSpace()
            let body = try parseBraceGroup()
            var childParser = Parser(chars: Array(body))
            childParser.skipSpace()
            var text = ""
            if childParser.peekCommand("node") {
                try childParser.consumeCommand("node")
                childParser.skipSpace()
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "[" {
                    _ = try childParser.parseNodeBracketOptions()
                    childParser.skipSpace()
                }
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "(" {
                    _ = try childParser.parseParenName()
                    childParser.skipSpace()
                }
                text = try childParser.parseBraceGroup()
            } else if childParser.peekBareKeyword("node") {
                childParser.i += "node".count
                childParser.skipSpace()
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "[" {
                    _ = try childParser.parseNodeBracketOptions()
                    childParser.skipSpace()
                }
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "(" {
                    _ = try childParser.parseParenName()
                    childParser.skipSpace()
                }
                text = try childParser.parseBraceGroup()
            } else {
                text = body.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            var children: [TreeChildSpec] = []
            while childParser.peekBareKeyword("child") {
                children.append(try childParser.parseTreeChildBlock())
            }
            return TreeChildSpec(text: text, children: children)
        }

        mutating func parseTree() throws -> PictureElement {
            try consumeCommand("tree")
            skipSpace()
            let opts = parseTreeBracketOptions()
            skipSpace()
            let rootText = try parseBraceGroup()
            var children: [TreeChildSpec] = []
            while peekBareKeyword("child") {
                children.append(try parseTreeChildBlock())
            }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .tree(
                TreeSpec(
                    rootText: rootText,
                    children: children,
                    growDown: opts.growDown,
                    levelDistanceCm: opts.levelDistanceCm,
                    siblingDistanceCm: opts.siblingDistanceCm,
                    nodeDraw: opts.nodeDraw
                )
            )
        }

        mutating func parseMindmap() throws -> PictureElement {
            try consumeCommand("mindmap")
            skipSpace()
            if i < chars.count, chars[i] == "[" {
                while i < chars.count, chars[i] != "]" { i += 1 }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            let rootText = try parseBraceGroup()
            var children: [TreeChildSpec] = []
            while peekBareKeyword("child") {
                children.append(try parseTreeChildBlock())
            }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .tree(
                TreeSpec(
                    rootText: rootText,
                    children: children,
                    mindmap: true,
                    mindmapLevelDistanceCm: 5.0,
                    nodeDraw: true
                )
            )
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
            return .matrix(MatrixOfNodesSpec(
                rows: rows,
                columnSepCm: spacing.columnSepCm,
                rowSepCm: spacing.rowSepCm,
                matrixOfNodes: spacing.matrixOfNodes
            ))
        }

        struct MatrixBracketSpacing {
            var columnSepCm: Double?
            var rowSepCm: Double?
            var matrixOfNodes: Bool = false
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
                if key == "matrix of nodes" {
                    spacing.matrixOfNodes = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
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
                anchor: style.anchor,
                perpOffsetCm: style.perpOffsetCm,
                sloped: style.sloped
            ))
        }

        struct AttachedNodeBracketStyle {
            var pos: Double = 0.5
            var innerSepCm: Double = 0
            var outerSepCm: Double = 0
            var minimumSizeCm: Double?
            var textAlign: NodeTextAlign = .center
            var anchor: NodeAnchor = .center
            var perpOffsetCm: Double = 0
            var sloped: Bool = false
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
                if key == "sloped" {
                    style.sloped = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "above" {
                    style.anchor = .south
                    if i < chars.count, chars[i] == "=" {
                        i += 1
                        let (value, unit) = try parseDimensionValue()
                        style.perpOffsetCm = unit.toCentimeters(value)
                    } else {
                        style.perpOffsetCm = 0.1
                    }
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
            var style = try parseNodeBracketOptions()
            var name: String?
            if i < chars.count, chars[i] == "(" {
                name = try parseParenName()
            }
            skipSpace()
            if !style.fitIDs.isEmpty {
                _ = try? parseBraceGroup()
                skipSpace()
                if i < chars.count, chars[i] == ";" { i += 1 }
                return .fitNode(FitNodeSpec(
                    id: name,
                    fitIDs: style.fitIDs,
                    innerSepCm: style.innerSepCm,
                    draw: style.draw,
                    fill: style.fill
                ))
            }
            let at: Coordinate
            if peek("at") {
                i += 2
                skipSpace()
                at = try parseCoordinate()
            } else if style.relativePlacement != nil {
                at = .cartesian(x: 0, y: 0, unit: .centimeter)
            } else if !coordinate, i < chars.count, chars[i] == "{" {
                at = .cartesian(x: 0, y: 0, unit: .centimeter)
            } else {
                throw PictureParseError.unexpected("expected 'at' in node")
            }
            skipSpace()
            if i < chars.count, chars[i] == "[" {
                let extra = try parseNodeBracketOptions()
                if extra.draw { style.draw = true }
                if extra.fill { style.fill = true }
                if extra.dropShadow { style.dropShadow = true }
                if extra.shape != .rectangle { style.shape = extra.shape }
                if extra.minimumSizeCm != nil { style.minimumSizeCm = extra.minimumSizeCm }
                if extra.circleThrough != nil { style.circleThrough = extra.circleThrough }
                if extra.innerSepCm != 0 { style.innerSepCm = extra.innerSepCm }
                if extra.outerSepCm != 0 { style.outerSepCm = extra.outerSepCm }
                style.anchor = extra.anchor != .center ? extra.anchor : style.anchor
            }
            let text = coordinate ? "" : try parseBraceGroup()
            skipSpace()
            if !coordinate, peekBareKeyword("child") {
                var children: [TreeChildSpec] = []
                while peekBareKeyword("child") {
                    children.append(try parseTreeChildBlock())
                }
                skipSpace()
                if i < chars.count, chars[i] == ";" { i += 1 }
                return .tree(
                    TreeSpec(
                        rootText: text,
                        children: children,
                        growDown: pictureGrowDown,
                        levelDistanceCm: pictureMindmap ? 5.0 : pictureLevelDistanceCm,
                        siblingDistanceCm: pictureSiblingDistanceCm,
                        mindmap: pictureMindmap,
                        mindmapLevelDistanceCm: 5.0,
                        nodeDraw: style.draw || pictureMindmap
                    )
                )
            }
            if i < chars.count, chars[i] == ";" { i += 1 }
            var spec = NodeSpec(at: at, text: text, innerSepCm: style.innerSepCm, outerSepCm: style.outerSepCm)
            spec.id = name
            spec.minimumSizeCm = style.minimumSizeCm
            spec.textAlign = style.textAlign
            spec.draw = style.draw
            spec.fill = style.fill
            spec.dropShadow = style.dropShadow
            spec.shape = style.shape
            spec.anchor = style.anchor
            spec.relativePlacement = style.relativePlacement
            spec.circleThrough = style.circleThrough
            return .node(spec)
        }

        mutating func parseRelativeOfValue(direction: NodeRelativeDirection) throws -> NodeRelativePlacement {
            var distanceCm = PictureNodePositioning.defaultNodeDistanceCm
            if i < chars.count, (chars[i].isNumber || chars[i] == ".") {
                let (value, unit) = try parseDimensionValue()
                distanceCm = unit.toCentimeters(value)
                skipSpace()
            }
            guard peek("of") else {
                throw PictureParseError.unexpected("expected 'of' in relative positioning")
            }
            i += 2
            skipSpace()
            let nameStart = i
            while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" {
                i += 1
            }
            let ofNode = String(chars[nameStart..<i]).trimmingCharacters(in: .whitespaces)
            guard !ofNode.isEmpty else {
                throw PictureParseError.unexpected("expected node name after 'of'")
            }
            return NodeRelativePlacement(direction: direction, ofNode: ofNode, distanceCm: distanceCm)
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
            var fill: Bool = false
            var shape: NodeShapeKind = .rectangle
            var dropShadow: Bool = false
            var anchor: NodeAnchor = .center
            var fitIDs: [String] = []
            var relativePlacement: NodeRelativePlacement?
            var circleThrough: Coordinate?
        }

        mutating func parseNodeBracketOptions() throws -> NodeBracketStyle {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return NodeBracketStyle() }
            i += 1
            var style = NodeBracketStyle()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("drop shadow") {
                    i += "drop shadow".count
                    style.dropShadow = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key.isEmpty {
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "draw" {
                    style.draw = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "fill" {
                    style.fill = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "concept" {
                    style.draw = true
                    style.fill = true
                    style.shape = .circle
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "fit" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    style.fitIDs = try parseFitCoordinateList()
                    continue
                } else if key == "circle through" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    if i < chars.count, chars[i] == "{" {
                        i += 1
                        skipSpace()
                    }
                    style.circleThrough = try parseCoordinate()
                    skipSpace()
                    if i < chars.count, chars[i] == "}" { i += 1 }
                    style.shape = .circle
                    style.innerSepCm = 0
                    style.outerSepCm = 0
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
                } else if let direction = NodeRelativeDirection.fromBracketKey(key) {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    style.relativePlacement = try parseRelativeOfValue(direction: direction)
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

        mutating func parseBracketGroup() throws -> String {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else {
                throw PictureParseError.unexpected("expected '[' at \(i)")
            }
            i += 1
            let start = i
            while i < chars.count, chars[i] != "]" { i += 1 }
            let inner = String(chars[start..<i])
            if i < chars.count, chars[i] == "]" { i += 1 }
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
            case .pathOnly: try consumeCommand("path")
            case .fill: try consumeCommand("fill")
            case .fillDraw: try consumeCommand("filldraw")
            case .clip: try consumeCommand("clip")
            case .shade: try consumeCommand("shade")
            case .shadeDraw: try consumeCommand("shadedraw")
            case .pattern: try consumeCommand("pattern")
            }
            let pathOpts = try parsePathBracketOptions(for: action)
            var segments: [PathSegment] = []
            skipSpace()
            if peekBareKeyword("svg") {
                i += 3
                skipSpace()
                guard i < chars.count, chars[i] == "\"" else {
                    throw PictureParseError.unexpected("expected quoted svg path")
                }
                i += 1
                let start = i
                while i < chars.count, chars[i] != "\"" { i += 1 }
                let svg = String(chars[start..<i])
                if i < chars.count { i += 1 }
                skipSpace()
                if i < chars.count, chars[i] == ";" { i += 1 }
                let cmPerUnit = pathOpts.pathScaleCmPerUnit ?? (2.54 / 72.0)
                segments = PictureSvgPath.segments(from: svg, cmPerUnit: cmPerUnit)
                return PathSpec(
                    action: action,
                    segments: segments,
                    arrowStart: pathOpts.arrowStart,
                    arrowEnd: pathOpts.arrowEnd,
                    arrowStartScale: pathOpts.arrowStartScale,
                    arrowEndScale: pathOpts.arrowEndScale,
                    dashed: pathOpts.dashed,
                    doublePath: pathOpts.doublePath,
                    doubleDistanceCm: pathOpts.doubleDistanceCm,
                    shortenCm: pathOpts.shortenCm,
                    shade: pathOpts.shade,
                    pattern: pathOpts.pattern,
                    fillColor: pathOpts.fillColor,
                    pathFading: pathOpts.pathFading,
                    pathScaleCmPerUnit: pathOpts.pathScaleCmPerUnit,
                    namePath: pathOpts.namePath,
                    nameIntersections: pathOpts.nameIntersections,
                    applyDecoration: pathOpts.applyDecoration,
                    decoration: pathOpts.decoration
                )
            }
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
            var shade = pathOpts.shade
            if action == .shade || action == .shadeDraw, shade == nil {
                shade = ShadeSpec(kind: .axialVertical(
                    top: RGBColor(r: 0, g: 0, b: 0),
                    bottom: RGBColor(r: 1, g: 1, b: 1)
                ))
            }
            return PathSpec(
                action: action,
                segments: segments,
                arrowStart: pathOpts.arrowStart,
                arrowEnd: pathOpts.arrowEnd,
                arrowStartScale: pathOpts.arrowStartScale,
                arrowEndScale: pathOpts.arrowEndScale,
                dashed: pathOpts.dashed,
                doublePath: pathOpts.doublePath,
                doubleDistanceCm: pathOpts.doubleDistanceCm,
                shortenCm: pathOpts.shortenCm,
                shade: shade,
                pattern: pathOpts.pattern,
                fillColor: pathOpts.fillColor,
                pathFading: pathOpts.pathFading,
                pathScaleCmPerUnit: pathOpts.pathScaleCmPerUnit,
                namePath: pathOpts.namePath,
                nameIntersections: pathOpts.nameIntersections,
                applyDecoration: pathOpts.applyDecoration,
                decoration: pathOpts.decoration
            )
        }

        mutating func ingestTikzset(_ body: String) throws {
            var sub = Parser(chars: Array(body))
            sub.inheritedPathStyles = inheritedPathStyles
            while sub.i < sub.chars.count {
                sub.skipSpace()
                var name = ""
                while sub.i < sub.chars.count, sub.chars[sub.i] != "/" {
                    name.append(sub.chars[sub.i])
                    sub.i += 1
                }
                name = name.trimmingCharacters(in: .whitespaces)
                guard sub.peek("/.style") else { break }
                sub.i += "/.style".count
                sub.skipSpace()
                guard sub.i < sub.chars.count, sub.chars[sub.i] == "{" else { break }
                let inner = try sub.parseBraceContent()
                let wrapped = "[" + inner + "]"
                var optParser = Parser(chars: Array(wrapped))
                optParser.inheritedPathStyles = inheritedPathStyles
                let opts = try optParser.parsePathBracketOptions()
                if !name.isEmpty {
                    inheritedPathStyles[name] = opts
                }
                sub.skipSpace()
                if sub.i < sub.chars.count, sub.chars[sub.i] == "," { sub.i += 1 }
            }
        }

        static func mergePathOptions(_ base: inout PathDrawOptions, from inherited: PathDrawOptions) {
            if inherited.dashed { base.dashed = true }
            if inherited.arrowEnd != nil { base.arrowEnd = inherited.arrowEnd }
            if inherited.arrowStart != nil { base.arrowStart = inherited.arrowStart }
            if inherited.arrowEndScale != nil { base.arrowEndScale = inherited.arrowEndScale }
            if inherited.arrowStartScale != nil { base.arrowStartScale = inherited.arrowStartScale }
            if inherited.doublePath { base.doublePath = true }
            if inherited.doubleDistanceCm != nil { base.doubleDistanceCm = inherited.doubleDistanceCm }
            if inherited.applyDecoration { base.applyDecoration = true }
            if inherited.decoration != nil { base.decoration = inherited.decoration }
        }

        struct PathDrawOptions {
            var arrowStart: ArrowTipKind?
            var arrowEnd: ArrowTipKind?
            var arrowStartScale: Double?
            var arrowEndScale: Double?
            var dashed: Bool = false
            var doublePath: Bool = false
            var doubleDistanceCm: Double?
            var shortenCm: Double?
            var shade: ShadeSpec?
            var pattern: PatternSpec?
            var fillColor: RGBColor?
            var pathFading: BuiltinFading?
            var namePath: String?
            var nameIntersections: NameIntersectionsSpec?
            var pathScaleCmPerUnit: Double?
            var applyDecoration: Bool = false
            var decoration: PathDecorationKind?
        }

        mutating func parsePathBracketOptions(for action: PathAction = .draw) throws -> PathDrawOptions {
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
                if peek("decorate") {
                    i += 8
                    opts.applyDecoration = true
                    continue
                }
                if peek("decoration") {
                    i += "decoration".count
                    skipSpace()
                    if i < chars.count, chars[i] == "=" { i += 1 }
                    skipSpace()
                    let inner = try parseBraceContent()
                    if let deco = PictureDecorations.parseDecorationBody(inner) {
                        opts.decoration = deco
                    }
                    continue
                }
                if peek("double") {
                    i += 6
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    opts.doublePath = true
                    continue
                }
                if peek("double distance") {
                    i += "double distance".count
                    skipSpace()
                    if i < chars.count, chars[i] == "=" { i += 1 }
                    skipSpace()
                    let (value, unit) = try parseDimensionValue()
                    opts.doublePath = true
                    opts.doubleDistanceCm = unit.toCentimeters(value)
                    continue
                }
                if peek("draw") {
                    i += 4
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("pattern color") {
                    i += "pattern color".count
                    skipSpace()
                    if i < chars.count, chars[i] == "=" { i += 1 }
                    skipSpace()
                    let word = parseWordToken()
                    if let rgb = rgbColor(named: word) {
                        let existing = opts.pattern
                        opts.pattern = PatternSpec(
                            patternName: existing?.patternName ?? "north east lines",
                            options: existing?.options ?? [:],
                            color: rgb
                        )
                    }
                    continue
                }
                if parsePatternKeyOption(into: &opts) {
                    continue
                }
                if parseColorKeyOption(into: &opts) {
                    continue
                }
                if let fading = parsePathFadingOption() {
                    opts.pathFading = fading
                    continue
                }
                if let fill = parseBareFillColorOption() {
                    opts.fillColor = fill
                    continue
                }
                if let namePath = parseNamePathOption() {
                    opts.namePath = namePath
                    continue
                }
                if let ix = parseNameIntersectionsOption() {
                    opts.nameIntersections = ix
                    continue
                }
                if peek("north east lines") {
                    i += "north east lines".count
                    opts.pattern = PatternSpec(patternName: "north east lines", color: opts.pattern?.color)
                    continue
                }
                if peek("dots") {
                    i += 4
                    opts.pattern = PatternSpec(patternName: "dots", color: opts.pattern?.color)
                    continue
                }
                if peek("grid") {
                    i += 4
                    opts.pattern = PatternSpec(patternName: "grid", color: opts.pattern?.color)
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
                if parseMetaArrowBracket(into: &opts) {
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
                if peek("scale") {
                    i += 5
                    skipSpace()
                    if i < chars.count, chars[i] == "=" { i += 1 }
                    skipSpace()
                    let (value, unit) = try parseDimensionValue()
                    opts.pathScaleCmPerUnit = unit.toCentimeters(value)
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
                let styleStart = i
                var styleKey = ""
                while i < chars.count, chars[i].isLetter || chars[i] == "_" {
                    styleKey.append(chars[i])
                    i += 1
                }
                if let inherited = inheritedPathStyles[styleKey], !styleKey.isEmpty {
                    if i >= chars.count || chars[i] == "]" || chars[i] == "," {
                        Parser.mergePathOptions(&opts, from: inherited)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                }
                i = styleStart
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

        mutating func parseMetaArrowBracket(into opts: inout PathDrawOptions) -> Bool {
            let prefixes: [(String, Bool)] = [("-{", false), ("<{", true)]
            for (prefix, atStart) in prefixes {
                guard peek(prefix) else { continue }
                i += prefix.count
                var name = ""
                while i < chars.count, chars[i].isLetter {
                    name.append(chars[i])
                    i += 1
                }
                skipSpace()
                var scale: Double?
                if i < chars.count, chars[i] == "[" {
                    i += 1
                    while i < chars.count, chars[i] != "]" {
                        skipSpace()
                        if peek("scale") {
                            i += 5
                            skipSpace()
                            if i < chars.count, chars[i] == "=" { i += 1 }
                            scale = try? parseNumber()
                        }
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                    }
                    if i < chars.count, chars[i] == "]" { i += 1 }
                }
                skipSpace()
                if i < chars.count, chars[i] == "}" { i += 1 }
                let kind = arrowTipName(name) ?? .default
                if atStart {
                    opts.arrowStart = kind
                    opts.arrowStartScale = scale
                } else {
                    opts.arrowEnd = kind
                    opts.arrowEndScale = scale
                }
                return true
            }
            return false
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
            if peekBareKeyword("to") {
                i += 2
                skipSpace()
                let coord = try parseCoordinate()
                return .line(coord)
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
            if peek("parabola") {
                i += "parabola".count
                skipSpace()
                if peek("bend") {
                    i += "bend".count
                    skipSpace()
                    let bend = try parseCoordinate()
                    skipSpace()
                    let end = try parseCoordinate()
                    return .parabolaBend(bend: bend, end: end)
                }
                let end = try parseCoordinate()
                return .parabola(end: end)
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
                if i < chars.count, chars[i] == "[" {
                    i += 1
                    skipSpace()
                    guard peek("radius") else {
                        throw PictureParseError.unexpected("expected radius in circle options")
                    }
                    i += "radius".count
                    skipSpace()
                    guard i < chars.count, chars[i] == "=" else {
                        throw PictureParseError.unexpected("expected '=' after circle radius")
                    }
                    i += 1
                    skipSpace()
                    let r = try parseNumber()
                    let unit = try parseOptionalUnit(fallback: .centimeter)
                    skipSpace()
                    if i < chars.count, chars[i] == "]" { i += 1 }
                    skipSpace()
                    return .circle(radius: r, unit: unit)
                }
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
            var useTable = false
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
                if key == "table" {
                    useTable = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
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
            if peek("table") {
                i += 5
                skipSpace()
            }
            if peek("file") {
                i += 4
                skipSpace()
                guard i < chars.count, chars[i] == "{" else {
                    throw PictureParseError.unexpected("plot file needs brace path")
                }
                let path = try parseBraceContent()
                return PlotSpec(data: .file(relativePath: path))
            }
            if useTable || (i < chars.count && chars[i] == "{") {
                guard i < chars.count, chars[i] == "{" else {
                    throw PictureParseError.unexpected("plot table needs brace data")
                }
                let body = try parseBraceContent()
                let rows = try PicturePlot.parseWhitespaceTable(body)
                return PlotSpec(data: .table(rows: rows))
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
            return PlotSpec(
                data: .sampled(
                    domainStart: domainStart,
                    domainEnd: domainEnd,
                    samples: samples,
                    kind: kind
                )
            )
        }

        mutating func parseBraceContent() throws -> String {
            guard i < chars.count, chars[i] == "{" else {
                throw PictureParseError.unexpected("expected brace")
            }
            i += 1
            var depth = 1
            var out = ""
            while i < chars.count, depth > 0 {
                let c = chars[i]
                if c == "{" { depth += 1 }
                if c == "}" {
                    depth -= 1
                    if depth == 0 {
                        i += 1
                        break
                    }
                }
                out.append(c)
                i += 1
            }
            return out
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
                    return .calcProjection(point: lineA, lineA: a, lineB: lineB)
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
            if i < chars.count, chars[i] == "(" {
                let save = i
                i += 1
                skipSpace()
                let nameStart = i
                while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "-" {
                    i += 1
                }
                let name = String(chars[nameStart..<i]).trimmingCharacters(in: .whitespaces)
                skipSpace()
                if i < chars.count, chars[i] == ")", !name.isEmpty {
                    let nextIdx = i + 1
                    if nextIdx >= chars.count || chars[nextIdx] != "," {
                        i += 1
                        skipSpace()
                        return .named(name)
                    }
                }
                i = save
            }
            guard i < chars.count, chars[i] == "(" else {
                throw PictureParseError.unexpected("expected '(' at \(i)")
            }
            i += 1
            skipSpace()
            if peek("barycentric cs:") {
                i += "barycentric cs:".count
                skipSpace()
                let weights = try parseBarycentricWeights()
                skipSpace()
                guard i < chars.count, chars[i] == ")" else {
                    throw PictureParseError.unexpected("expected ')' in barycentric coordinate")
                }
                i += 1
                skipSpace()
                return .barycentric(weights: weights)
            }
            if peek("canvas cs:") {
                i += "canvas cs:".count
                skipSpace()
                let canvas = try parseCanvasXY()
                skipSpace()
                guard i < chars.count, chars[i] == ")" else {
                    throw PictureParseError.unexpected("expected ')' in canvas coordinate")
                }
                i += 1
                skipSpace()
                return .canvas(x: canvas.x, y: canvas.y, xUnit: canvas.xUnit, yUnit: canvas.yUnit)
            }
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
            if i < chars.count, chars[i] == "," {
                i += 1
                skipSpace()
                let z = try parseNumber()
                skipSpace()
                guard i < chars.count, chars[i] == ")" else {
                    throw PictureParseError.unexpected("expected ')' in 3d coordinate")
                }
                i += 1
                skipSpace()
                return .threeD(x: first, y: y, z: z, unit: .centimeter)
            }
            guard i < chars.count, chars[i] == ")" else {
                throw PictureParseError.unexpected("expected ')' in coordinate")
            }
            i += 1
            skipSpace()
            return .cartesian(x: first, y: y, unit: .centimeter)
        }

        mutating func parsePic() throws -> PictureElement {
            try consumeCommand("pic")
            skipSpace()
            var draw = false
            var radiusCm = 0.25
            if i < chars.count, chars[i] == "[" {
                let raw = try parseBracketGroup()
                let parts = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                for part in parts {
                    if part == "draw" {
                        draw = true
                    } else if part.lowercased().hasPrefix("angle radius") {
                        guard let eq = part.firstIndex(of: "=") else { continue }
                        let val = String(part[part.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                        var tmp = Parser(chars: Array(val), i: 0)
                        let num = try tmp.parseNumber()
                        let unit = try tmp.parseOptionalUnit(fallback: .centimeter)
                        radiusCm = unit.toCentimeters(num)
                    }
                }
            }
            skipSpace()
            let inner = try parseBraceGroup()
            guard let eq = inner.firstIndex(of: "=") else {
                throw PictureParseError.unexpected("pic brace missing =")
            }
            let key = inner[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = inner[inner.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            guard key == "angle" else {
                throw PictureParseError.unexpected("unsupported pic key \(key)")
            }
            let names = val.split(separator: "-")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard names.count >= 3 else {
                throw PictureParseError.unexpected("angle pic needs three names A--B--C")
            }
            let spec = AnglePicSpec(
                legStart: names[0],
                vertex: names[1],
                legEnd: names[2],
                radiusCm: radiusCm,
                draw: draw
            )
            if i < chars.count, chars[i] == ";" { i += 1 }
            skipSpace()
            return .anglePic(spec)
        }

        mutating func parseFitCoordinateList() throws -> [String] {
            var ids: [String] = []
            skipSpace()
            while i < chars.count, chars[i] == "(" {
                ids.append(try parseParenName())
                skipSpace()
            }
            return ids
        }

        mutating func parseBarycentricWeights() throws -> [String: Double] {
            var weights: [String: Double] = [:]
            while i < chars.count, chars[i] != ")" {
                let nameStart = i
                while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "-" {
                    i += 1
                }
                let name = String(chars[nameStart..<i]).trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else {
                    throw PictureParseError.unexpected("barycentric coordinate missing point name")
                }
                skipSpace()
                guard i < chars.count, chars[i] == "=" else {
                    throw PictureParseError.unexpected("expected '=' in barycentric weight")
                }
                i += 1
                skipSpace()
                let weight = try parseNumber()
                weights[name] = weight
                skipSpace()
                if i < chars.count, chars[i] == "," {
                    i += 1
                    skipSpace()
                }
            }
            return weights
        }

        mutating func parseCanvasXY() throws -> (x: Double, y: Double, xUnit: LengthUnit, yUnit: LengthUnit) {
            func parseAxis(_ letter: Character) throws -> (Double, LengthUnit) {
                guard peek(String(letter) + "=") else {
                    throw PictureParseError.unexpected("canvas cs missing \(letter)=")
                }
                i += 2
                skipSpace()
                let value = try parseNumber()
                skipSpace()
                let unit = try parseOptionalUnit(fallback: .centimeter)
                return (value, unit)
            }
            let xPair = try parseAxis("x")
            skipSpace()
            guard i < chars.count, chars[i] == "," else {
                throw PictureParseError.unexpected("expected ',' in canvas coordinate")
            }
            i += 1
            skipSpace()
            let yPair = try parseAxis("y")
            return (xPair.0, yPair.0, xPair.1, yPair.1)
        }

        mutating func parseWordToken() -> String {
            skipSpace()
            let start = i
            while i < chars.count, chars[i].isLetter || chars[i] == "-" || chars[i] == " " || chars[i] == "." {
                if chars[i] == " " && i > start {
                    let next = i + 1
                    if next < chars.count, chars[next].isLetter { i += 1; continue }
                    break
                }
                i += 1
            }
            return String(chars[start..<i]).trimmingCharacters(in: .whitespaces)
        }

        func rgbColor(named name: String) -> RGBColor? {
            switch name.lowercased() {
            case "black": return RGBColor(r: 0, g: 0, b: 0)
            case "white": return RGBColor(r: 1, g: 1, b: 1)
            case "red": return RGBColor(r: 1, g: 0, b: 0)
            case "green": return RGBColor(r: 0, g: 0.5, b: 0)
            case "blue": return RGBColor(r: 0, g: 0, b: 1)
            case "yellow": return RGBColor(r: 1, g: 1, b: 0)
            case "orange": return RGBColor(r: 1, g: 0.65, b: 0)
            case "gray", "grey": return RGBColor(r: 0.5, g: 0.5, b: 0.5)
            case "cyan": return RGBColor(r: 0, g: 1, b: 1)
            case "magenta": return RGBColor(r: 1, g: 0, b: 1)
            default: return nil
            }
        }

        mutating func parseColorKeyOption(into opts: inout PathDrawOptions) -> Bool {
            let colorKeys = [
                "top color", "bottom color", "left color", "right color",
                "inner color", "outer color", "ball color",
            ]
            for key in colorKeys {
                if !peek(key) { continue }
                i += key.count
                skipSpace()
                guard i < chars.count, chars[i] == "=" else { return true }
                i += 1
                skipSpace()
                let word = parseWordToken()
                guard let rgb = rgbColor(named: word) else { return true }
                let existing = opts.shade?.kind
                switch key {
                case "top color":
                    let bottom = (existing.flatMap { if case .axialVertical(_, let b) = $0 { return b } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .axialVertical(top: rgb, bottom: bottom))
                case "bottom color":
                    let top = (existing.flatMap { if case .axialVertical(let t, _) = $0 { return t } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .axialVertical(top: top, bottom: rgb))
                case "left color":
                    let right = (existing.flatMap { if case .axialHorizontal(_, let r) = $0 { return r } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .axialHorizontal(left: rgb, right: right))
                case "right color":
                    let left = (existing.flatMap { if case .axialHorizontal(let l, _) = $0 { return l } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .axialHorizontal(left: left, right: rgb))
                case "inner color":
                    let outer = (existing.flatMap { if case .radial(_, let o) = $0 { return o } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .radial(inner: rgb, outer: outer))
                case "outer color":
                    let inner = (existing.flatMap { if case .radial(let i, _) = $0 { return i } else { return nil } }) ?? rgb
                    opts.shade = ShadeSpec(kind: .radial(inner: inner, outer: rgb))
                case "ball color":
                    opts.shade = ShadeSpec(kind: .radial(inner: rgb, outer: RGBColor(r: 0.1, g: 0.2, b: 0.6)))
                default: break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
                return true
            }
            if peek("shading") {
                i += "shading".count
                skipSpace()
                guard i < chars.count, chars[i] == "=" else { return true }
                i += 1
                skipSpace()
                let name = parseWordToken()
                if let kind = PictureShadingCatalog.resolve(name) {
                    opts.shade = ShadeSpec(kind: kind)
                } else {
                    opts.shade = ShadeSpec(kind: .catalog(name))
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
                return true
            }
            for pattern in ["north east lines", "dots", "grid"] {
                if peek(pattern) {
                    i += pattern.count
                    opts.pattern = PatternSpec(patternName: pattern)
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    return true
                }
            }
            if peek("pattern") {
                i += "pattern".count
                skipSpace()
                guard i < chars.count, chars[i] == "=" else { return true }
                i += 1
                skipSpace()
                let word = parseWordToken()
                switch word.lowercased() {
                case "north east lines", "dots", "grid":
                    opts.pattern = PatternSpec(patternName: word)
                default:
                    break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
                return true
            }
            let bareColors = [
                "black", "white", "red", "green", "blue", "yellow", "orange", "gray", "grey", "cyan", "magenta",
            ]
            for name in bareColors {
                if peek(name) {
                    i += name.count
                    skipSpace()
                    if i >= chars.count || chars[i] == "," || chars[i] == "]" {
                        if let rgb = rgbColor(named: name) {
                            opts.fillColor = rgb
                        }
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        return true
                    }
                    i -= name.count
                }
            }
            return false
        }

        static func extractDeclarePatternName(_ body: String) -> String? {
            let normalized = body.replacingOccurrences(of: "\n", with: " ")
            guard let range = normalized.range(of: "name=") else { return nil }
            var tail = normalized[range.upperBound...].trimmingCharacters(in: .whitespaces)
            if tail.hasPrefix("{") {
                tail = String(tail.dropFirst())
                if let end = tail.firstIndex(of: "}") {
                    return String(tail[..<end]).trimmingCharacters(in: .whitespaces)
                }
            }
            if let stop = tail.firstIndex(where: { $0 == "," || $0 == "}" }) {
                return String(tail[..<stop]).trimmingCharacters(in: .whitespaces)
            }
            return tail.isEmpty ? nil : tail
        }

        mutating func parsePatternKeyOption(into opts: inout PathDrawOptions) -> Bool {
            guard peek("pattern"), !peek("pattern color") else { return false }
            i += "pattern".count
            skipSpace()
            guard i < chars.count, chars[i] == "=" else { return false }
            i += 1
            skipSpace()
            if i < chars.count, chars[i] == "{" {
                do {
                    let (name, options) = try parseMetaPatternBracedValue()
                    opts.pattern = PatternSpec(patternName: name, options: options, color: opts.pattern?.color)
                    return true
                } catch {
                    return false
                }
            }
            let word = parseWordToken()
            guard !word.isEmpty else { return false }
            switch word.lowercased() {
            case "north east lines", "dots", "grid":
                opts.pattern = PatternSpec(patternName: word, color: opts.pattern?.color)
            default:
                opts.pattern = PatternSpec(patternName: word, options: [:], color: opts.pattern?.color)
            }
            return true
        }

        mutating func parseMetaPatternBracedValue() throws -> (String, [String: String]) {
            guard i < chars.count, chars[i] == "{" else {
                throw PictureParseError.unexpected("meta pattern brace")
            }
            i += 1
            skipSpace()
            var name = ""
            while i < chars.count, chars[i].isLetter {
                name.append(chars[i])
                i += 1
            }
            guard !name.isEmpty else {
                throw PictureParseError.unexpected("meta pattern name")
            }
            let options = try parseMetaPatternKeyOptions()
            skipSpace()
            guard i < chars.count, chars[i] == "}" else {
                throw PictureParseError.unexpected("meta pattern close")
            }
            i += 1
            skipSpace()
            return (name, options)
        }

        mutating func parseMetaPatternKeyOptions() throws -> [String: String] {
            guard i < chars.count, chars[i] == "[" else { return [:] }
            i += 1
            var options: [String: String] = [:]
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != ",", chars[i] != "]" {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                i += 1
                skipSpace()
                var value = ""
                while i < chars.count, chars[i] != ",", chars[i] != "]" {
                    value.append(chars[i])
                    i += 1
                }
                options[key] = value.trimmingCharacters(in: .whitespaces)
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return options
        }

        mutating func parsePathFadingOption() -> BuiltinFading? {
            guard peek("path fading") else { return nil }
            i += "path fading".count
            skipSpace()
            guard i < chars.count, chars[i] == "=" else { return nil }
            i += 1
            skipSpace()
            let raw = parseFadingNameToken()
            skipSpace()
            if i < chars.count, chars[i] == "," { i += 1 }
            return PictureFadingCatalog.resolve(raw)
        }

        mutating func parseBareFillColorOption() -> RGBColor? {
            skipSpace()
            let start = i
            let word = parseWordToken()
            guard i > start, let rgb = rgbColor(named: word) else {
                i = start
                return nil
            }
            skipSpace()
            if i < chars.count, chars[i] == "," { i += 1 }
            return rgb
        }

        mutating func parseFadingNameToken() -> String {
            skipSpace()
            for (name, _) in PictureFadingCatalog.resolveNamesByLength {
                if peek(name) {
                    i += name.count
                    return name
                }
            }
            return parseWordToken()
        }

        mutating func parseNamePathOption() -> String? {
            guard peek("name path") else { return nil }
            i += "name path".count
            skipSpace()
            guard i < chars.count, chars[i] == "=" else { return nil }
            i += 1
            skipSpace()
            let word = parseWordToken()
            skipSpace()
            if i < chars.count, chars[i] == "," { i += 1 }
            return word.isEmpty ? nil : word
        }

        mutating func parseNameIntersectionsOption() -> NameIntersectionsSpec? {
            guard peek("name intersections") else { return nil }
            i += "name intersections".count
            skipSpace()
            guard i < chars.count, chars[i] == "=" else { return nil }
            i += 1
            skipSpace()
            guard i < chars.count, chars[i] == "{" else { return nil }
            let inner = (try? parseBraceGroup()) ?? ""
            let ofPart = inner.lowercased()
            guard let ofRange = ofPart.range(of: "of=") else { return nil }
            let rest = String(ofPart[ofRange.upperBound...])
            let names = rest.split(separator: "and").map { $0.trimmingCharacters(in: .whitespaces) }
            var prefix = "intersection"
            if let byRange = inner.range(of: "by=") {
                let tail = String(inner[byRange.upperBound...])
                if let close = tail.firstIndex(where: { $0 == "," || $0 == "}" }) {
                    prefix = String(tail[..<close]).trimmingCharacters(in: .whitespaces)
                }
            }
            skipSpace()
            if i < chars.count, chars[i] == "," { i += 1 }
            return NameIntersectionsSpec(of: names, byPrefix: prefix)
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