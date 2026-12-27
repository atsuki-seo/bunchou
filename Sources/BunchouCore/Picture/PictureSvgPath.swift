import Foundation

enum PictureSvgPath {
    static func segments(from data: String, cmPerUnit: Double) -> [PathSegment] {
        let tokens = tokenize(data)
        var out: [PathSegment] = []
        var i = 0
        var x: Double = 0
        var y: Double = 0

        func coord(_ idx: inout Int) -> (Double, Double)? {
            guard idx < tokens.count, let nx = Double(tokens[idx]) else { return nil }
            idx += 1
            guard idx < tokens.count, let ny = Double(tokens[idx]) else { return nil }
            idx += 1
            return (nx, ny)
        }

        while i < tokens.count {
            let cmd = tokens[i]
            i += 1
            switch cmd {
            case "M":
                guard let (nx, ny) = coord(&i) else { break }
                x = nx * cmPerUnit
                y = ny * cmPerUnit
                out.append(.move(.cartesian(x: x, y: y, unit: .centimeter)))
            case "L":
                while let (nx, ny) = coord(&i) {
                    x = nx * cmPerUnit
                    y = ny * cmPerUnit
                    out.append(.line(.cartesian(x: x, y: y, unit: .centimeter)))
                }
            case "l":
                while let (dx, dy) = coord(&i) {
                    x += dx * cmPerUnit
                    y += dy * cmPerUnit
                    out.append(.line(.cartesian(x: x, y: y, unit: .centimeter)))
                }
            case "H":
                while i < tokens.count, let nx = Double(tokens[i]) {
                    i += 1
                    x = nx * cmPerUnit
                    out.append(.line(.cartesian(x: x, y: y, unit: .centimeter)))
                }
            case "V":
                while i < tokens.count, let ny = Double(tokens[i]) {
                    i += 1
                    y = ny * cmPerUnit
                    out.append(.line(.cartesian(x: x, y: y, unit: .centimeter)))
                }
            case "Z", "z":
                out.append(.close)
            default:
                break
            }
        }
        return out
    }

    private static func tokenize(_ raw: String) -> [String] {
        var tokens: [String] = []
        var i = raw.startIndex
        while i < raw.endIndex {
            let c = raw[i]
            if c.isWhitespace || c == "," {
                i = raw.index(after: i)
                continue
            }
            if c.isLetter {
                let start = i
                i = raw.index(after: i)
                while i < raw.endIndex, raw[i].isLetter { i = raw.index(after: i) }
                tokens.append(String(raw[start..<i]))
                continue
            }
            if c == "-" || c == "+" || c == "." || c.isNumber {
                let start = i
                if c == "-" || c == "+" { i = raw.index(after: i) }
                while i < raw.endIndex, raw[i].isNumber || raw[i] == "." { i = raw.index(after: i) }
                tokens.append(String(raw[start..<i]))
                continue
            }
            i = raw.index(after: i)
        }
        return tokens
    }
}