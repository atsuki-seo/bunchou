import Foundation

public struct BodyTokens: Sendable, Codable {
    public var fontSize: Double
    public var lineHeight: Double
    public var captionSize: Double
    public var abstractSize: Double
    public var abstractLeading: Double
    public var referenceSize: Double

    public init(
        fontSize: Double,
        lineHeight: Double,
        captionSize: Double,
        abstractSize: Double,
        abstractLeading: Double,
        referenceSize: Double
    ) {
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.captionSize = captionSize
        self.abstractSize = abstractSize
        self.abstractLeading = abstractLeading
        self.referenceSize = referenceSize
    }
}

public struct StyleBundle: Sendable {
    public var canonicalName: String
    public var paper: String
    public var pageWidthPt: Double
    public var pageHeightPt: Double
    public var defaultColumns: Int
    public var marginTopMM: Double
    public var marginBottomMM: Double
    public var marginLeftMM: Double
    public var marginRightMM: Double
    public var columnGapMM: Double
    public var body: BodyTokens
    public var frontMatterLayout: String
    public var frontMatterSteps: [FrontMatterStep]
    public var headingRules: HeadingRules
    public var theoremRules: TheoremRules
    public var displayMathRules: DisplayMathRules
    public var referenceListRules: ReferenceListRules
    public var headingLevel1SizePt: Double?
    public var authorMayOverride: Set<String>
    public var submissionTrim: String
    public var finalTrim: String
    public var pageBands: PageBandGeometry
    public var notesPolicy: NotesPolicy
    /// Maps localized `==` title (e.g. 謝辞) to acknowledgments | references | appendix.
    public var sectionAliases: [String: String]
    public var blockProgression: BlockProgression
    public var floats: FloatHouseStyle
    /// Cell padding as a fraction of table character size. Default 0.5; floor 0.25.
    public var tableCellPadEm: Double
}

/// Document-class token for table cell padding, measured from the rule edge.
public enum TableCellPadEm {
    public static let defaultValue = 0.5
    public static let floor = 0.25
}

public struct StyleCatalog: Sendable {
    public var bundles: [String: StyleBundle]

    public init(bundles: [String: StyleBundle]) {
        self.bundles = bundles
    }

    public static func load(extraDirectories: [URL] = []) throws -> StyleCatalog {
        StyleCatalog(bundles: try DocumentClassLoader.loadAll(extraDirectories: extraDirectories))
    }

    public static let userAgentDefaultStyleName = "article"

    public func canonicalName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if bundles[trimmed] != nil { return trimmed }
        return trimmed
    }

    public func bundle(named raw: String) -> StyleBundle? {
        bundles[canonicalName(raw)]
    }

    public func resolvedBundle(for manuscriptStyle: String) -> StyleBundle? {
        let trimmed = manuscriptStyle.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return bundle(named: Self.userAgentDefaultStyleName)
        }
        return bundle(named: trimmed)
    }
}

public enum StyleRegistry {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var cachedCatalog: StyleCatalog?
    private nonisolated(unsafe) static var storedExtraStyleDirectories: [URL] = []

    public static var extraStyleDirectories: [URL] {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storedExtraStyleDirectories
        }
        set {
            lock.lock()
            storedExtraStyleDirectories = newValue
            lock.unlock()
        }
    }

    public static func loadedCatalog() throws -> StyleCatalog {
        lock.lock()
        defer { lock.unlock() }
        if let cachedCatalog { return cachedCatalog }
        let loaded = try StyleCatalog.load(extraDirectories: storedExtraStyleDirectories)
        cachedCatalog = loaded
        return loaded
    }

    public static func resetCaches() {
        lock.lock()
        cachedCatalog = nil
        lock.unlock()
    }

    public static func canonicalName(_ raw: String) throws -> String {
        try loadedCatalog().canonicalName(raw)
    }

    public static func bundle(named raw: String) throws -> StyleBundle? {
        try loadedCatalog().bundle(named: raw)
    }

    public static let userAgentDefaultStyleName = StyleCatalog.userAgentDefaultStyleName

    public static func resolvedBundle(for manuscriptStyle: String) throws -> StyleBundle? {
        try loadedCatalog().resolvedBundle(for: manuscriptStyle)
    }
}

public enum BunchouConfig {
    public static func defaultStyle(manuscriptPath: String?) -> String? {
        var dirs: [URL] = []
        if let manuscriptPath {
            dirs.append(URL(fileURLWithPath: manuscriptPath).deletingLastPathComponent())
        }
        dirs.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
        for dir in dirs {
            let url = dir.appendingPathComponent("bunchou.toml")
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            if let style = parseDefaultStyle(text) { return style }
        }
        return nil
    }

    static func parseDefaultStyle(_ text: String) -> String? {
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var t = String(line).trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("#") { continue }
            if t.hasPrefix("default_style") {
                if let eq = t.firstIndex(of: "=") {
                    t = String(t[t.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                }
                t = t.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                return t.isEmpty ? nil : t
            }
        }
        return nil
    }
}

public enum StyleResolution {
    public static func resolve(
        _ ms: inout Manuscript,
        cliStyle: String?,
        configDefaultStyle: String?,
        styles: StyleCatalog? = nil
    ) throws {
        let styles = try styles ?? StyleRegistry.loadedCatalog()
        let fromMs = ms.setup.style.trimmingCharacters(in: .whitespaces)
        let chosen: String
        if !fromMs.isEmpty {
            chosen = fromMs
        } else if let cli = cliStyle?.trimmingCharacters(in: .whitespaces), !cli.isEmpty {
            chosen = cli
        } else if let cfg = configDefaultStyle?.trimmingCharacters(in: .whitespaces), !cfg.isEmpty {
            chosen = cfg
        } else {
            chosen = ""
        }
        let bundle: StyleBundle
        if chosen.isEmpty {
            guard let ua = styles.resolvedBundle(for: "") else {
                throw ParseError.message("missing style")
            }
            bundle = ua
        } else {
            guard let named = styles.bundle(named: chosen) else {
                throw ParseError.message("unknown style: \(chosen)")
            }
            bundle = named
            ms.setup.style = bundle.canonicalName
        }
        let f = ms.preambleFlags
        if !f.paper { ms.setup.paper = bundle.paper }
        if !f.columns { ms.setup.columns = bundle.defaultColumns }
        if !f.marginTop { ms.setup.marginTopMM = bundle.marginTopMM }
        if !f.marginBottom { ms.setup.marginBottomMM = bundle.marginBottomMM }
        if !f.marginLeft { ms.setup.marginLeftMM = bundle.marginLeftMM }
        if !f.marginRight { ms.setup.marginRightMM = bundle.marginRightMM }
        if !f.columnGap { ms.setup.columnGapMM = bundle.columnGapMM }
        try validateOverrides(ms, bundle: bundle)
        ms.notesPolicy = mergeNotesPolicy(bundle: bundle.notesPolicy, manuscript: ms)
        if ms.setup.trim == "final", !f.paper {
            ms.setup.paper = bundle.finalTrim
        } else if !f.paper {
            ms.setup.paper = bundle.submissionTrim
        }
        if !f.language {
            ms.setup.textLayoutProfile = TextLayoutProfileResolution.defaultProfile
        }
        if !f.blockProgression {
            ms.setup.blockProgression = bundle.blockProgression
        }
        ms.setup.hyphenationEnabled = ms.setup.textLayoutProfile != .jlreq
    }

    static func mergeNotesPolicy(bundle: NotesPolicy, manuscript: Manuscript) -> NotesPolicy {
        var out = bundle
        let f = manuscript.preambleFlags
        if f.endnoteIdPrefix { out.endnote.idPrefix = manuscript.notesPolicy.endnote.idPrefix }
        if f.endnoteMarkSymbol { out.endnote.markSymbol = manuscript.notesPolicy.endnote.markSymbol }
        if f.endnotePlacement { out.endnote.placement = manuscript.notesPolicy.endnote.placement }
        if f.warichuDelimiters { out.warichu = manuscript.notesPolicy.warichu }
        return out
    }

    static func validateOverrides(_ ms: Manuscript, bundle: StyleBundle) throws {
        let allowed = bundle.authorMayOverride
        if ms.setup.fontSize != nil, !allowed.contains("font-size") {
            throw ParseError.message("this style does not allow font-size")
        }
        if ms.setup.lineHeight != nil, !allowed.contains("line-height") {
            throw ParseError.message("this style does not allow line-height")
        }
        if ms.setup.defaultTextAlign != .justify, !allowed.contains("text-align") {
            throw ParseError.message("this style does not allow text-align")
        }
        if ms.setup.headingFontSizePt != nil, !allowed.contains("heading-font-size") {
            throw ParseError.message("this style does not allow heading-font-size")
        }
        for block in ms.blocks {
            switch block {
            case .paragraph(_, let align):
                if align != .justify, !allowed.contains("text-align") {
                    throw ParseError.message("this style does not allow text-align")
                }
            case .heading(let level, _, let align, let size):
                if align != .left, !allowed.contains("text-align") {
                    throw ParseError.message("this style does not allow text-align")
                }
                if level == 1, size != nil, !allowed.contains("heading-font-size") {
                    throw ParseError.message("this style does not allow heading-font-size")
                }
                if level != 1, size != nil {
                    throw ParseError.message("heading-font-size is allowed only on level-1 headings")
                }
            case .list(let list):
                try validateListBlock(list, allowed: allowed)
            default:
                break
            }
        }
    }

    private static func validateListBlock(_ list: ListBlock, allowed: Set<String>) throws {
        for item in list.items {
            if case .term = item.marker { continue }
            for block in item.blocks {
                switch block {
                case .paragraph(_, let align):
                    if align != .justify, !allowed.contains("text-align") {
                        throw ParseError.message("this style does not allow text-align")
                    }
                case .list(let nested):
                    try validateListBlock(nested, allowed: allowed)
                default:
                    break
                }
            }
        }
    }
}

public enum PaperSize {
    public static func points(for paper: String) -> (width: Double, height: Double) {
        switch paper.lowercased() {
        case "letter", "us-letter", "us letter":
            return (612.0, 792.0)
        case "b5", "jis-b5":
            return (515.91, 728.50)
        default:
            return (595.28, 841.89)
        }
    }
}