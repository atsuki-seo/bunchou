import Foundation

extension PictureParse.Parser {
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
            var sub = PictureParse.Parser(chars: Array(body))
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
                if sub.i < sub.chars.count, sub.chars[sub.i] == "=" {
                    sub.i += 1
                    sub.skipSpace()
                }
                guard sub.i < sub.chars.count, sub.chars[sub.i] == "{" else { break }
                let inner = try sub.parseBraceContent()
                let wrapped = "[" + inner + "]"
                var optParser = PictureParse.Parser(chars: Array(wrapped))
                optParser.inheritedPathStyles = inheritedPathStyles
                let opts = try optParser.parsePathBracketOptions()
                if !name.isEmpty {
                    inheritedPathStyles[name] = opts
                    sub.inheritedPathStyles[name] = opts
                }
                sub.skipSpace()
                if sub.i < sub.chars.count, sub.chars[sub.i] == "," { sub.i += 1 }
            }
            inheritedPathStyles = sub.inheritedPathStyles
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
                if consumeNamedTipArrow(into: &opts) {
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
                        PictureParse.Parser.mergePathOptions(&opts, from: inherited)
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

        mutating func consumeNamedTipArrow(into opts: inout PathDrawOptions) -> Bool {
            let names = ["hooks", "hook", "latex", "stealth", "triangle", "Bracket", "bracket", "To", "to", "Barrett", "barrett", "Triangle"]
            for name in names {
                if peek("\(name)->") {
                    i += name.count + 2
                    if let kind = arrowTipName(name) {
                        opts.arrowStart = kind
                        opts.arrowEnd = opts.arrowEnd ?? .default
                        return true
                    }
                }
                if peek("<-\(name)") {
                    i += 2 + name.count
                    if let kind = arrowTipName(name) {
                        opts.arrowStart = opts.arrowStart ?? .default
                        opts.arrowEnd = kind
                        return true
                    }
                }
            }
            return false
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
            if i < chars.count, chars[i] == ">" || chars[i] == "<" {
                i = start
                return nil
            }
            let parts = token.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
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
}
