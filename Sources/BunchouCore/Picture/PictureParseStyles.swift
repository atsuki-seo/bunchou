import Foundation

extension PictureParse.Parser {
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
