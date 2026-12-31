import Foundation

extension PictureParse.Parser {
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
                        var tmp = PictureParse.Parser(chars: Array(val), i: 0)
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
}
