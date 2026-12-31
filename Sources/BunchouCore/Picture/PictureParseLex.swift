import Foundation

extension PictureParse.Parser {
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
}
