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

        init(chars: [Character], i: Int = 0) {
            self.chars = chars
            self.i = i
        }

        mutating func skipSpace() {
            while i < chars.count, chars[i].isWhitespace { i += 1 }
        }
    }
}
