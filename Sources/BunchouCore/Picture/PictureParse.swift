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
            try parser.skipSpace()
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
            if peekCommand("draw") || peekCommand("path") {
                return try .path(parseDrawPath(action: .draw))
            }
            if peekCommand("fill") {
                return try .path(parseDrawPath(action: .fill))
            }
            throw PictureParseError.unexpected("unsupported picture command at \(i)")
        }

        func peekCommand(_ name: String) -> Bool {
            guard chars[i] == "\\" else { return false }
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
            var segments: [PathSegment] = []
            while i < chars.count {
                skipSpace()
                if i >= chars.count { break }
                if chars[i] == ";" { i += 1; break }
                if chars[i] == "\\" { break }
                segments.append(try parsePathSegment())
            }
            return PathSpec(action: action, segments: segments)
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
            if chars[i] == "h" {
                i += 1
                let v = try parseNumber()
                return .horizontal(v, unit: .centimeter)
            }
            if chars[i] == "v" {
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
            let coord = try parseCoordinate()
            return .move(coord)
        }

        func peek(_ s: String) -> Bool {
            guard i + s.count <= chars.count else { return false }
            return String(chars[i..<(i + s.count)]) == s
        }

        mutating func parseCoordinate() throws -> Coordinate {
            skipSpace()
            guard chars[i] == "(" else {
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