public struct PageSetup: Sendable {
    public var paper: String = "A4"
    public var columns: Int = 1
    public var marginTopMM: Double = 30
    public var marginBottomMM: Double = 25
    public var marginLeftMM: Double = 20
    public var marginRightMM: Double = 20
    public var columnGapMM: Double = 7

    public init() {}
}

public struct TitleBlock: Sendable {
    public var title: String?
    public var authors: [String] = []
    public var affiliations: [String] = []
    public var englishTitle: String?
    public var englishAuthors: [String] = []
}

public enum Inline: Sendable {
    case text(String)
    case ruby(base: String, ruby: String, kind: RubyKind)
    case kenten(String)
    case noteMark(String)
    case math(String)
    case citation(String)
}

public enum RubyKind: Sendable {
    case mono, group, jukugo
}

public struct Footnote: Sendable {
    public var id: String
    public var inlines: [Inline]
}

public enum Block: Sendable {
    case heading(String)
    case paragraph([Inline])
    case table(rows: [[[Inline]]])
    case columnBreak
    case figure(path: String, caption: [Inline])
    case displayMath(String)
    case references([[Inline]])
}

public struct Manuscript: Sendable {
    public var setup: PageSetup
    public var title: TitleBlock
    public var blocks: [Block]
    public var footnotes: [Footnote]
}

public enum ParseError: Error, CustomStringConvertible {
    case message(String)
    public var description: String {
        switch self { case .message(let s): return s }
    }
}
