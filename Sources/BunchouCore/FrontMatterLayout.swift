import Foundation

public struct FrontMatterStep: Sendable, Codable {
    public var kind: String
    public var field: String?
    public var align: String?
    public var prefix: String?
    public var indentMM: Double?
    public var sizePt: Double?
    public var sizeToken: String?
    public var sizeScale: Double?
    public var sizeAdjustPt: Double?
    public var leadingPt: Double?
    public var leadingToken: String?
    public var leadingScale: Double?
    public var gapAfterPt: Double?
    public var role: String?
    public var skipIfEmpty: Bool?
}

public enum FrontMatterLayoutLoader {
    private static let legacyMap: [String: String] = [
        "researchArticle": "research-article",
        "journal": "research-article",
        "conference": "conference",
        "letter": "letter",
    ]

    public static func steps(named name: String) -> [FrontMatterStep] {
        let key = legacyMap[name] ?? name
        if let loaded = loadPreset(key) { return loaded }
        return []
    }

    private static func loadPreset(_ name: String) -> [FrontMatterStep]? {
        guard let url = bundleURL()?.appendingPathComponent("\(name).json"),
              let data = try? Data(contentsOf: url),
              let steps = try? JSONDecoder().decode([FrontMatterStep].self, from: data) else { return nil }
        return steps
    }

    private static func bundleURL() -> URL? {
        #if SWIFT_PACKAGE
        return Bundle.module.resourceURL?.appendingPathComponent("FrontMatterLayouts", isDirectory: true)
        #else
        return nil
        #endif
    }
}

enum FrontMatterPlacer {
    static func place(
        steps: [FrontMatterStep],
        title: TitleBlock,
        metadata: ArticleMetadata,
        y startY: Double,
        left: Double,
        right: Double,
        options: LayoutOptions,
        body: BodyTokens,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) -> Double {
        var y = startY
        let width = right - left
        for step in steps {
            switch step.kind {
            case "gap":
                y -= step.gapAfterPt ?? 0
            case "authorRow":
                guard let field = step.field else { continue }
                let strings = strings(for: field, title: title, metadata: metadata)
                if strings.isEmpty, step.skipIfEmpty == true { continue }
                let size = resolveSize(step, options: options, body: body)
                y -= size
                Typesetter.placeAuthorRow(strings, y: y, size: size, markSize: options.markSize, left: left, right: right, measurer: measurer, into: &glyphs)
                y -= step.gapAfterPt ?? 4
            case "wrapped":
                guard let field = step.field, let text = string(for: field, title: title, metadata: metadata), !text.isEmpty else { continue }
                let size = resolveSize(step, options: options, body: body)
                let lineH = resolveLeading(step, size: size, body: body)
                let inset = (step.indentMM ?? 0) * Typesetter.mm
                let composed = (step.prefix ?? "") + text
                y = Typesetter.placeWrapped(composed, x: left + inset, width: width - 2 * inset, y: y, size: size, lineH: lineH, measurer: measurer, role: decodeRole(step.role), into: &glyphs)
                y -= step.gapAfterPt ?? 0
            case "plain":
                guard let field = step.field else { continue }
                guard let raw = string(for: field, title: title, metadata: metadata), !raw.isEmpty else {
                    if step.skipIfEmpty == true { continue }
                    continue
                }
                let text = (step.prefix ?? "") + raw
                let size = resolveSize(step, options: options, body: body)
                if let lead = step.leadingToken != nil ? resolveLeading(step, size: size, body: body) : nil {
                    y -= lead
                } else {
                    y -= size
                }
                let inset = (step.indentMM ?? 0) * Typesetter.mm
                let w = Typesetter.width(of: text, size: size, measurer: measurer, role: decodeRole(step.role))
                let x: Double
                switch step.align?.lowercased() {
                case "center":
                    x = left + inset + max(0, (width - 2 * inset - w) / 2)
                case "right":
                    x = right - inset - w
                default:
                    x = left + inset
                }
                Typesetter.place(text, x: x, y: y, size: size, measurer: measurer, role: decodeRole(step.role), into: &glyphs)
                y -= step.gapAfterPt ?? 0
            default:
                break
            }
        }
        return y
    }

    private static func strings(for field: String, title: TitleBlock, metadata: ArticleMetadata) -> [String] {
        switch field {
        case "authors": return title.authors
        case "affiliations": return title.affiliations
        case "englishAuthors": return title.englishAuthors
        case "englishAffiliations": return title.englishAffiliations
        default: return []
        }
    }

    private static func string(for field: String, title: TitleBlock, metadata: ArticleMetadata) -> String? {
        switch field {
        case "title": return title.title
        case "manuscriptType": return title.manuscriptType
        case "abstract": return title.abstract
        case "abstractEn": return title.abstractEn
        case "keywords": return title.keywords
        case "keywordsEn": return title.keywordsEn
        case "englishTitle": return title.englishTitle
        case "receivedDate": return metadata.receivedDate
        case "acceptedDate": return metadata.acceptedDate
        case "volume": return metadata.volume
        case "issue": return metadata.issue
        default: return nil
        }
    }

    private static func resolveSize(_ step: FrontMatterStep, options: LayoutOptions, body: BodyTokens) -> Double {
        if let pt = step.sizePt { return pt }
        var size = tokenSize(step.sizeToken, options: options, body: body) ?? body.fontSize
        if let scale = step.sizeScale { size *= scale }
        if let adj = step.sizeAdjustPt { size += adj }
        return size
    }

    private static func resolveLeading(_ step: FrontMatterStep, size: Double, body: BodyTokens) -> Double {
        if let pt = step.leadingPt { return pt }
        if let token = step.leadingToken, let v = tokenLeading(token, body: body) {
            if let scale = step.leadingScale { return v * scale }
            return v
        }
        if let scale = step.leadingScale { return size * scale }
        return size * 1.2
    }

    private static func tokenSize(_ token: String?, options: LayoutOptions, body: BodyTokens) -> Double? {
        guard let token else { return nil }
        switch token {
        case "body.fontSize": return body.fontSize
        case "abstractSize": return body.abstractSize
        case "layout.titleSize": return options.titleSize
        case "layout.authorSize": return options.authorSize
        case "layout.noteSize": return options.noteSize
        case "layout.markSize": return options.markSize
        default: return nil
        }
    }

    private static func tokenLeading(_ token: String, body: BodyTokens) -> Double? {
        switch token {
        case "body.lineHeight": return body.lineHeight
        case "abstractLeading": return body.abstractLeading
        default: return nil
        }
    }

    private static func decodeRole(_ raw: String?) -> FontRole {
        switch raw {
        case "latinBold": return .latinBold
        case "latinRoman": return .latinRoman
        case "mono": return .mono
        case "jpSans": return .jpSans
        default: return .jpSerif
        }
    }
}