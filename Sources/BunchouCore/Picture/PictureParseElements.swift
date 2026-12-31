import Foundation

extension PictureParse.Parser {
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
}
