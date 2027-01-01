import Foundation

public struct PreambleFlags: Sendable {
    public var blockProgression = false
    public var language = false
    public var style = false
    public var paper = false
    public var columns = false
    public var marginTop = false
    public var marginBottom = false
    public var marginLeft = false
    public var marginRight = false
    public var columnGap = false
    public var trim = false
    public var endnotePlacement = false
    public var endnoteIdPrefix = false
    public var endnoteMarkSymbol = false
    public var warichuDelimiters = false

    public init() {}
}

public enum TextAlign: String, Sendable {
    case justify
    case left
    case center
    case right
}

public struct PageSetup: Sendable {
    public var paper: String = "A4"
    public var columns: Int = 1
    public var marginTopMM: Double = 30
    public var marginBottomMM: Double = 25
    public var marginLeftMM: Double = 20
    public var marginRightMM: Double = 20
    public var columnGapMM: Double = 7
    public var style: String = ""
    public var language: String = ""
    public var textLayoutProfile: TextLayoutProfile = .jlreq
    public var blockProgression: BlockProgression = .horizontal
    public var hyphenationEnabled: Bool = true
    public var fontSize: Double? = nil
    public var lineHeight: Double? = nil
    public var defaultTextAlign: TextAlign = .justify
    public var headingFontSizePt: Double? = nil
    public var trim: String = "submission"

    public init() {}
}

public struct TitleBlock: Sendable {
    public var title: String?
    public var manuscriptType: String?
    public var authors: [String] = []
    public var affiliations: [String] = []
    public var englishAffiliations: [String] = []
    public var englishTitle: String?
    public var englishAuthors: [String] = []
    public var abstract: String?
    public var abstractEn: String?
    public var keywords: String?
    public var keywordsEn: String?
    /// When non-empty, replaces level-1 `#` as the running-mark source (`running-title:`).
    public var runningTitle: String?
    public var volume: String?
    public var issue: String?
    public var received: String?
    public var accepted: String?

    public var hasAbstractBlock: Bool {
        abstract != nil || abstractEn != nil || keywords != nil || keywordsEn != nil
    }
}

public enum Inline: Sendable {
    case text(String)
    case ruby(base: String, ruby: String, kind: RubyKind)
    case kenten(String)
    case noteMark(String)
    case endnoteMark(String)
    case warichu(upper: String, lower: String)
    case tatechuyoko(String)
    case math(String)
    case citation(String)
    case xref(String)
}

public enum RubyKind: Sendable {
    case mono, group, jukugo
}

public struct Footnote: Sendable {
    public var id: String
    public var inlines: [Inline]
}

public struct Endnote: Sendable {
    public var id: String
    public var inlines: [Inline]
}

public enum EndnotePlacement: String, Sendable {
    case paragraph
    case document
}

public struct Caption: Sendable {
    public var japanese: [Inline]
    public var english: [Inline]
}

public enum TheoremKind: String, Sendable {
    case theorem, lemma, definition, proof
}

public struct ListingBlock: Sendable {
    public var lang: String
    public var caption: Caption
    public var highlight: Bool
    public var lines: [String]
    public var label: String?

    public init(lang: String, caption: Caption, highlight: Bool, lines: [String], label: String? = nil) {
        self.lang = lang
        self.caption = caption
        self.highlight = highlight
        self.lines = lines
        self.label = label
    }
}

public struct AlgorithmBlock: Sendable {
    public var caption: Caption
    public var input: String
    public var output: String
    public var lines: [String]
    public var label: String?

    public init(caption: Caption, input: String, output: String, lines: [String], label: String? = nil) {
        self.caption = caption
        self.input = input
        self.output = output
        self.lines = lines
        self.label = label
    }
}

public struct FigureBlock: Sendable {
    public var path: String
    public var diagramSource: String?
    public var pictureSource: String?
    public var umlSource: String? = nil
    public var mermaidSource: String? = nil
    public var caption: Caption
    public var label: String?
    public var span: Bool
    public var width: FigureWidthSpec = .unspecified
    public var heightPt: Double? = nil
    public var aspect: Double? = nil
    public var placement: PlacementSpecifier? = nil
}

public struct TableBlock: Sendable {
    public var columnSpecs: [TableColumnSpec]?
    public var rows: [[TableCell]]
    public var caption: Caption
    public var label: String?
    public var rules: TableRulesStyle
    public var span: Bool
    public var headerRows: Int
    public var placement: PlacementSpecifier? = nil
}

public struct DisplayMath: Sendable {
    public var source: String
    public var label: String?
}

public enum ListKind: String, Sendable {
    case itemize, enumerate, description
}

public enum ListTightness: Sendable {
    case tight, loose
}

public enum ListMarker: Sendable {
    case bullet
    case ordinal(Int)
    case term([Inline])
}

public struct ListItem: Sendable {
    public var marker: ListMarker
    public var blocks: [Block]
}

public struct ListBlock: Sendable {
    public var kind: ListKind
    public var tightness: ListTightness
    public var items: [ListItem]
}

public enum Block: Sendable {
    case heading(level: Int, text: String, align: TextAlign, fontSizePt: Double?)
    case paragraph([Inline], align: TextAlign)
    case table(TableBlock)
    case columnBreak
    case figure(FigureBlock)
    case displayMath(DisplayMath)
    case references([[Inline]])
    case theorem(kind: TheoremKind, body: [Inline], label: String?)
    case listing(ListingBlock)
    case algorithm(AlgorithmBlock)
    case acknowledgment([[Inline]])
    case appendix
    case list(ListBlock)
}

public struct Manuscript: Sendable {
    public var setup: PageSetup
    public var title: TitleBlock
    public var bandLiterals: [PageBandLiteralKey: String]
    public var blocks: [Block]
    public var footnotes: [Footnote]
    public var endnotes: [Endnote]
    public var notesPolicy: NotesPolicy
    public var preambleFlags: PreambleFlags

    public var endnotePlacement: EndnotePlacement {
        get { notesPolicy.endnote.placement }
        set { notesPolicy.endnote.placement = newValue }
    }

    public init(
        setup: PageSetup,
        title: TitleBlock,
        bandLiterals: [PageBandLiteralKey: String] = [:],
        blocks: [Block],
        footnotes: [Footnote],
        endnotes: [Endnote] = [],
        notesPolicy: NotesPolicy = .standard,
        preambleFlags: PreambleFlags = PreambleFlags()
    ) {
        self.setup = setup
        self.title = title
        self.bandLiterals = bandLiterals
        self.blocks = blocks
        self.footnotes = footnotes
        self.endnotes = endnotes
        self.notesPolicy = notesPolicy
        self.preambleFlags = preambleFlags
    }
}

public final class ParserContext: @unchecked Sendable {
    public var path: String?
    public var line: Int?
    public var styles: StyleCatalog
    public var resources: ResourceLocator

    private static let key = "bunchou.parse.context"

    public static var current: ParserContext? {
        get { Thread.current.threadDictionary[key] as? ParserContext }
        set {
            if let newValue {
                Thread.current.threadDictionary[key] = newValue
            } else {
                Thread.current.threadDictionary.removeObject(forKey: key)
            }
        }
    }

    public init(path: String?, styles: StyleCatalog, resources: ResourceLocator) {
        self.path = path
        self.line = path == nil ? nil : 1
        self.styles = styles
        self.resources = resources
    }

    static var path: String? {
        get { current?.path }
        set { current?.path = newValue }
    }

    static var line: Int? {
        get { current?.line }
        set { current?.line = newValue }
    }

    static var styles: StyleCatalog {
        current?.styles ?? StyleCatalog(bundles: [:])
    }

    static func begin(path: String?, styles: StyleCatalog, resources: ResourceLocator) {
        current = ParserContext(path: path, styles: styles, resources: resources)
    }

    static func end() {
        current = nil
    }
}

public struct ParseError: Error, CustomStringConvertible, Equatable {
    public var message: String
    public var path: String?
    public var line: Int?

    public init(message: String, path: String? = nil, line: Int? = nil) {
        self.message = message
        self.path = path
        self.line = line
    }

    public static func message(_ message: String) -> ParseError {
        ParseError(message: message, path: ParserContext.path, line: ParserContext.line)
    }

    public var description: String {
        switch (path, line) {
        case let (path?, line?):
            return "\(path):\(line): \(message)"
        case let (path?, nil):
            return "\(path): \(message)"
        case let (nil, line?):
            return "\(line): \(message)"
        default:
            return message
        }
    }
}

public enum FontRole: String, Sendable, CaseIterable {
    case jpSerif
    case jpSans
    case latinRoman
    case latinItalic
    case latinBold
    case math
    case mono
}
