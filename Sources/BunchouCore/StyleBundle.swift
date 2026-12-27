import Foundation

public enum FrontMatterKind: Sendable {
    case researchArticle
    case conference
    case letter
}

public enum HeadingNumbering: Sendable {
    case none
    case decimalDot
    case sectionTheorem
}

public enum TheoremNumbering: Sendable {
    case sequential
    case perSection
}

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
    public var frontMatter: FrontMatterKind
    public var heading: HeadingNumbering
    public var theoremNumbering: TheoremNumbering
    public var displayMathIndented: Bool
    public var referenceBracket: Bool
    public var headingLevel1SizePt: Double?
    public var authorMayOverride: Set<String>
    public var submissionTrim: String
    public var finalTrim: String
    public var submissionRunningHead: Bool
    public var pageFurniture: PageFurnitureMode
    public var notesPolicy: NotesPolicy
    public var runningHeadSource: RunningHeadSource
}

public enum StyleRegistry {
    public static let bundles: [String: StyleBundle] = DocumentClassLoader.loadAll()

    public static func canonicalName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if bundles[trimmed] != nil { return trimmed }
        return trimmed
    }

    public static func bundle(named raw: String) -> StyleBundle? {
        bundles[canonicalName(raw)]
    }

    static let legacyEmbeddedBundles: [String: StyleBundle] = [
        "jp-journal-2col": StyleBundle(
            canonicalName: "jp-journal-2col",
            paper: "A4",
            pageWidthPt: 595.28,
            pageHeightPt: 841.89,
            defaultColumns: 2,
            marginTopMM: 30,
            marginBottomMM: 25,
            marginLeftMM: 20,
            marginRightMM: 20,
            columnGapMM: 7,
            body: BodyTokens(
                fontSize: 9.574355267745954,
                lineHeight: 14.881889763779528,
                captionSize: 8.101377534246575,
                abstractSize: 8.837866400996264,
                abstractLeading: 12.755905511811024,
                referenceSize: 8.837866400996264
            ),
            frontMatter: .researchArticle,
            heading: .decimalDot,
            theoremNumbering: .sequential,
            displayMathIndented: true,
            referenceBracket: true,
            headingLevel1SizePt: 11.828037119,
            authorMayOverride: ["font-size", "line-height", "text-align", "heading-font-size"],
            submissionTrim: "A4",
            finalTrim: "B5",
            submissionRunningHead: false,
            pageFurniture: .whenTrim(.final, PageStyleDecode.journalFinalDefaults),
            notesPolicy: NotesPolicyDecode.load(nil),
            runningHeadSource: .headingMarkOnPage
        ),
        "jp-conference-2col": StyleBundle(
            canonicalName: "jp-conference-2col",
            paper: "A4",
            pageWidthPt: 595.28,
            pageHeightPt: 841.89,
            defaultColumns: 2,
            marginTopMM: 30,
            marginBottomMM: 25,
            marginLeftMM: 20,
            marginRightMM: 20,
            columnGapMM: 7,
            body: BodyTokens(
                fontSize: 10.5,
                lineHeight: 16.5,
                captionSize: 9.45,
                abstractSize: 9.975,
                abstractLeading: 15.225,
                referenceSize: 9.45
            ),
            frontMatter: .conference,
            heading: .none,
            theoremNumbering: .sequential,
            displayMathIndented: false,
            referenceBracket: false,
            headingLevel1SizePt: nil,
            authorMayOverride: ["font-size", "line-height", "text-align"],
            submissionTrim: "A4",
            finalTrim: "A4",
            submissionRunningHead: false,
            pageFurniture: .none,
            notesPolicy: .standard,
            runningHeadSource: .headingMarkOnPage
        ),
        "jp-math-article": StyleBundle(
            canonicalName: "jp-math-article",
            paper: "A4",
            pageWidthPt: 595.28,
            pageHeightPt: 841.89,
            defaultColumns: 1,
            marginTopMM: 25,
            marginBottomMM: 25,
            marginLeftMM: 25,
            marginRightMM: 25,
            columnGapMM: 7,
            body: BodyTokens(
                fontSize: 10.5,
                lineHeight: 16.5,
                captionSize: 9.45,
                abstractSize: 9.975,
                abstractLeading: 15.225,
                referenceSize: 9.45
            ),
            frontMatter: .conference,
            heading: .sectionTheorem,
            theoremNumbering: .perSection,
            displayMathIndented: false,
            referenceBracket: false,
            headingLevel1SizePt: nil,
            authorMayOverride: ["font-size", "line-height", "text-align"],
            submissionTrim: "A4",
            finalTrim: "B5",
            submissionRunningHead: false,
            pageFurniture: .whenTrim(.final, PageStyleDecode.mathFinalDefaults),
            notesPolicy: .standard,
            runningHeadSource: .headingMarkOnPage
        ),
        "jp-physics-article": StyleBundle(
            canonicalName: "jp-physics-article",
            paper: "A4",
            pageWidthPt: 595.28,
            pageHeightPt: 841.89,
            defaultColumns: 2,
            marginTopMM: 25,
            marginBottomMM: 25,
            marginLeftMM: 20,
            marginRightMM: 20,
            columnGapMM: 7,
            body: BodyTokens(
                fontSize: 9.0,
                lineHeight: 14.8,
                captionSize: 8.1,
                abstractSize: 8.55,
                abstractLeading: 12.4,
                referenceSize: 8.1
            ),
            frontMatter: .conference,
            heading: .none,
            theoremNumbering: .sequential,
            displayMathIndented: false,
            referenceBracket: false,
            headingLevel1SizePt: nil,
            authorMayOverride: ["font-size", "line-height", "text-align"],
            submissionTrim: "A4",
            finalTrim: "A4",
            submissionRunningHead: false,
            pageFurniture: .none,
            notesPolicy: .standard,
            runningHeadSource: .headingMarkOnPage
        ),
        "letter-article": StyleBundle(
            canonicalName: "letter-article",
            paper: "Letter",
            pageWidthPt: 612.0,
            pageHeightPt: 792.0,
            defaultColumns: 1,
            marginTopMM: 25.4,
            marginBottomMM: 25.4,
            marginLeftMM: 25.4,
            marginRightMM: 25.4,
            columnGapMM: 0,
            body: BodyTokens(
                fontSize: 10.0,
                lineHeight: 12.0,
                captionSize: 9.0,
                abstractSize: 10.0,
                abstractLeading: 12.0,
                referenceSize: 9.0
            ),
            frontMatter: .letter,
            heading: .decimalDot,
            theoremNumbering: .sequential,
            displayMathIndented: false,
            referenceBracket: false,
            headingLevel1SizePt: nil,
            authorMayOverride: ["font-size", "line-height", "text-align"],
            submissionTrim: "Letter",
            finalTrim: "Letter",
            submissionRunningHead: false,
            pageFurniture: .none,
            notesPolicy: .standard,
            runningHeadSource: .headingMarkOnPage
        ),
    ]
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
    public static func resolve(_ ms: inout Manuscript, cliStyle: String?, configDefaultStyle: String?) throws {
        let fromMs = ms.setup.style.trimmingCharacters(in: .whitespaces)
        let chosen: String
        if !fromMs.isEmpty {
            chosen = fromMs
        } else if let cli = cliStyle?.trimmingCharacters(in: .whitespaces), !cli.isEmpty {
            chosen = cli
        } else if let cfg = configDefaultStyle?.trimmingCharacters(in: .whitespaces), !cfg.isEmpty {
            chosen = cfg
        } else {
            throw ParseError.message("style がない")
        }
        guard let bundle = StyleRegistry.bundle(named: chosen) else {
            throw ParseError.message("未知の style: \(chosen)")
        }
        ms.setup.style = bundle.canonicalName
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
            throw ParseError.message("この style では font-size は使えない")
        }
        if ms.setup.lineHeight != nil, !allowed.contains("line-height") {
            throw ParseError.message("この style では line-height は使えない")
        }
        if ms.setup.defaultTextAlign != .justify, !allowed.contains("text-align") {
            throw ParseError.message("この style では text-align は使えない")
        }
        if ms.setup.headingFontSizePt != nil, !allowed.contains("heading-font-size") {
            throw ParseError.message("この style では heading-font-size は使えない")
        }
        for block in ms.blocks {
            switch block {
            case .paragraph(_, let align):
                if align != .justify, !allowed.contains("text-align") {
                    throw ParseError.message("この style では text-align は使えない")
                }
            case .heading(let level, _, let align, let size):
                if align != .left, !allowed.contains("text-align") {
                    throw ParseError.message("この style では text-align は使えない")
                }
                if level == 1, size != nil, !allowed.contains("heading-font-size") {
                    throw ParseError.message("この style では heading-font-size は使えない")
                }
                if level != 1, size != nil {
                    throw ParseError.message("heading-font-size は 1 段見出しだけ")
                }
            default:
                break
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