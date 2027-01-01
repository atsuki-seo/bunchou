public struct EndnotePolicy: Sendable, Equatable {
    public var idPrefix: String
    public var markSymbol: String
    public var placement: EndnotePlacement

    public init(idPrefix: String, markSymbol: String, placement: EndnotePlacement) {
        self.idPrefix = idPrefix
        self.markSymbol = markSymbol
        self.placement = placement
    }

    public func isEndnoteDefinition(id: String) -> Bool {
        !idPrefix.isEmpty && id.hasPrefix(idPrefix)
    }

    public func endnoteID(fromDefinition id: String) -> String {
        String(id.dropFirst(idPrefix.count))
    }

    public func markDisplay(id: String) -> String {
        switch markSymbol {
        case "*", "asterisk":
            return "*" + id
        case "＊", "fullwidth-asterisk":
            return "＊" + id
        case "none", "":
            return id
        default:
            return markSymbol + id
        }
    }
}

public struct WarichuPolicy: Sendable, Equatable {
    public var open: String
    public var separator: String
    public var close: String

    public init(open: String, separator: String, close: String) {
        self.open = open
        self.separator = separator
        self.close = close
    }

    public static let japaneseBracket = WarichuPolicy(open: "〔", separator: "｜", close: "〕")
}

public struct FigurePolicy: Sendable, Equatable {
    public var diagramEnvironment: String
    public var wrapBareSource: Bool

    public init(diagramEnvironment: String, wrapBareSource: Bool) {
        self.diagramEnvironment = diagramEnvironment
        self.wrapBareSource = wrapBareSource
    }

    public static let standard = FigurePolicy(diagramEnvironment: "diagram", wrapBareSource: true)
}

public struct NotesPolicy: Sendable, Equatable {
    public var endnote: EndnotePolicy
    public var warichu: WarichuPolicy
    public var figure: FigurePolicy

    public init(endnote: EndnotePolicy, warichu: WarichuPolicy, figure: FigurePolicy) {
        self.endnote = endnote
        self.warichu = warichu
        self.figure = figure
    }

    public static let standard = NotesPolicy(
        endnote: EndnotePolicy(idPrefix: "+", markSymbol: "fullwidth-asterisk", placement: .paragraph),
        warichu: .japaneseBracket,
        figure: .standard
    )
}

enum NotesPolicyDecode {
    static func load(_ file: NotesFile?, fileName: String) throws -> NotesPolicy {
        guard let file else { return .standard }
        let end = file.endnote
        let placement: EndnotePlacement
        if let raw = end?.placement {
            guard let parsed = EndnotePlacement(rawValue: raw) else {
                throw DocumentClassSchema.reject(fileName, key: "notes.endnote.placement", value: raw)
            }
            placement = parsed
        } else {
            placement = NotesPolicy.standard.endnote.placement
        }
        return NotesPolicy(
            endnote: EndnotePolicy(
                idPrefix: end?.idPrefix ?? NotesPolicy.standard.endnote.idPrefix,
                markSymbol: end?.markSymbol ?? NotesPolicy.standard.endnote.markSymbol,
                placement: placement
            ),
            warichu: WarichuPolicy(
                open: file.warichu?.open ?? WarichuPolicy.japaneseBracket.open,
                separator: file.warichu?.separator ?? WarichuPolicy.japaneseBracket.separator,
                close: file.warichu?.close ?? WarichuPolicy.japaneseBracket.close
            ),
            figure: FigurePolicy(
                diagramEnvironment: file.figure?.diagramEnvironment ?? FigurePolicy.standard.diagramEnvironment,
                wrapBareSource: file.figure?.wrapBareSource ?? FigurePolicy.standard.wrapBareSource
            )
        )
    }
}

struct NotesFile: Decodable {
    var endnote: EndnoteFile?
    var warichu: WarichuFile?
    var figure: FigureFile?
}

struct EndnoteFile: Decodable {
    var idPrefix: String?
    var markSymbol: String?
    var placement: String?
}

struct WarichuFile: Decodable {
    var open: String?
    var separator: String?
    var close: String?
}

struct FigureFile: Decodable {
    var diagramEnvironment: String?
    var wrapBareSource: Bool?
}