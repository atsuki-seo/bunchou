import Foundation
import Yams

extension Parser {
    static func parseManuscript(_ source: String) throws -> Manuscript {
        let (yaml, bodyLines, bodyStartLine) = try splitFrontMatter(source)
        var setup = PageSetup()
        var title = TitleBlock()
        var bandLiterals: [PageBandLiteralKey: String] = [:]
        var notesPolicy = NotesPolicy.standard
        var preambleFlags = PreambleFlags()
        try applyYAMLFrontMatter(
            yaml,
            setup: &setup,
            title: &title,
            bandLiterals: &bandLiterals,
            flags: &preambleFlags,
            notesPolicy: &notesPolicy
        )
        let blocks = try parseBody(
            bodyLines,
            bodyStartLine: bodyStartLine,
            setup: setup,
            profileStyle: setup.style,
            notesPolicy: notesPolicy,
            defaultAlign: setup.defaultTextAlign
        )
        return Manuscript(
            setup: setup,
            title: title,
            bandLiterals: bandLiterals,
            blocks: blocks.blocks,
            footnotes: blocks.footnotes,
            endnotes: blocks.endnotes,
            notesPolicy: notesPolicy,
            preambleFlags: preambleFlags
        )
    }

    private static func splitFrontMatter(_ source: String) throws -> (String, [String], Int) {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        ParserContext.line = 1
        guard let first = lines.first?.trimmingCharacters(in: .whitespaces), first == "---" else {
            throw ParseError.message("manuscript must start with YAML front matter ---")
        }
        var i = 1
        while i < lines.count {
            ParserContext.line = i + 1
            if lines[i].trimmingCharacters(in: .whitespaces) == "---" {
                let yaml = lines[1..<i].joined(separator: "\n")
                let body = Array(lines[(i + 1)...])
                return (yaml, body, i + 2)
            }
            i += 1
        }
        throw ParseError.message("YAML front matter is missing the closing ---")
    }

    private static let forbiddenPreambleKeys: Set<String> = [
        "paper", "columns", "margin-top", "margin-bottom", "margin-left", "margin-right", "column-gap", "style",
    ]

    static func applyYAMLFrontMatter(
        _ yaml: String,
        setup: inout PageSetup,
        title: inout TitleBlock,
        bandLiterals: inout [PageBandLiteralKey: String],
        flags: inout PreambleFlags,
        notesPolicy: inout NotesPolicy
    ) throws {
        ParserContext.line = 2
        guard let root = try Yams.load(yaml: yaml) as? [String: Any] else {
            throw ParseError.message("cannot parse YAML front matter")
        }
        for key in root.keys where forbiddenPreambleKeys.contains(key) {
            throw ParseError.message("YAML front matter cannot use \(key):; use profile:")
        }
        if root["folio"] != nil {
            throw ParseError.message("folio is not allowed in the preamble")
        }
        if root["header"] != nil || root["footer"] != nil {
            throw ParseError.message("header:/footer: are retired; use band-<slot>:")
        }
        for (key, value) in root where key.hasPrefix("band-") {
            let text = stringScalar(value) ?? ""
            try Parser.applyPreamble(
                key, text,
                setup: &setup, title: &title, bandLiterals: &bandLiterals,
                flags: &flags, notesPolicy: &notesPolicy
            )
        }
        if let profile = stringScalar(root["profile"]) {
            setup.style = profile
            flags.style = true
            if let bundle = ParserContext.styles.bundle(named: profile) {
                notesPolicy = bundle.notesPolicy
            }
        }
        if let v = stringScalar(root["manuscript-type"]) { title.manuscriptType = v }
        if let v = stringScalar(root["title"]) { title.title = v }
        if let v = stringScalar(root["title-en"]) { title.englishTitle = v }
        if let v = stringScalar(root["abstract"]) { title.abstract = v }
        if let v = stringScalar(root["abstract-en"]) { title.abstractEn = v }
        if let v = stringScalar(root["affiliation-en"]) { title.englishAffiliations.append(v) }
        if let v = stringScalar(root["running-title"]) { title.runningTitle = v }
        if let v = stringScalar(root["volume"]) { title.volume = v }
        if let v = stringScalar(root["issue"]) { title.issue = v }
        if let v = stringScalar(root["received"]) { title.received = v }
        if let v = stringScalar(root["accepted"]) { title.accepted = v }
        title.keywords = keywordsString(root["keywords"])
        title.keywordsEn = keywordsString(root["keywords-en"])
        if let authors = root["authors"] as? [[String: Any]] {
            title.authors = try flattenAuthors(authors, affiliations: root["affiliations"])
        }
        if let affs = root["affiliations"] as? [[String: Any]] {
            title.affiliations = affs.compactMap { flattenAffiliation($0) }
        }
        if let en = root["author-en"] as? [[String: Any]] {
            title.englishAuthors = en.compactMap { flattenEnglishAuthor($0) }
        }
        try applyScalarOverrides(root, setup: &setup, flags: &flags)
        try applyScalarNotes(root, notesPolicy: &notesPolicy, flags: &flags)
    }

    private static func keywordsString(_ value: Any?) -> String? {
        if let s = stringScalar(value) { return s }
        if let list = value as? [Any] {
            let parts = list.compactMap { stringScalar($0) }
            return parts.isEmpty ? nil : parts.joined(separator: ", ")
        }
        return nil
    }

    private static func stringScalar(_ value: Any?) -> String? {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return nil
    }

    private static func flattenAuthors(
        _ authors: [[String: Any]],
        affiliations: Any?
    ) throws -> [String] {
        authors.compactMap { row in
            guard let name = stringScalar(row["name"]) else { return nil }
            let mark = stringScalar(row["mark"]) ?? ""
            return name + mark
        }
    }

    private static func flattenAffiliation(_ row: [String: Any]) -> String? {
        guard let name = stringScalar(row["name"]) else { return nil }
        let mark = stringScalar(row["mark"]) ?? ""
        return name + mark
    }

    private static func flattenEnglishAuthor(_ row: [String: Any]) -> String? {
        guard let text = stringScalar(row["text"]) else { return nil }
        let mark = stringScalar(row["mark"]) ?? ""
        return mark + text
    }

    private static func applyScalarOverrides(
        _ root: [String: Any],
        setup: inout PageSetup,
        flags: inout PreambleFlags
    ) throws {
        if let v = stringScalar(root["font-size"]) {
            setup.fontSize = try Parser.ptValue(v, key: "font-size")
        }
        if let v = stringScalar(root["line-height"]) {
            setup.lineHeight = try Parser.ptValue(v, key: "line-height")
        }
        if let v = stringScalar(root["text-align"]) ?? stringScalar(root["align"]) {
            setup.defaultTextAlign = try Parser.parseTextAlignValue(v, key: "text-align")
        }
        if let v = stringScalar(root["heading-font-size"]) {
            setup.headingFontSizePt = try Parser.ptValue(v, key: "heading-font-size")
        }
        if let v = stringScalar(root["trim"]) {
            let t = v.trimmingCharacters(in: .whitespaces).lowercased()
            guard t == "submission" || t == "final" else {
                throw ParseError.message("trim must be submission or final")
            }
            setup.trim = t
            flags.trim = true
        }
        if let v = stringScalar(root["language"]) {
            setup.language = v
            setup.textLayoutProfile = try TextLayoutProfileResolution.mapLanguageToken(v)
            flags.language = true
        }
    }

    private static func applyScalarNotes(
        _ root: [String: Any],
        notesPolicy: inout NotesPolicy,
        flags: inout PreambleFlags
    ) throws {
        if let v = stringScalar(root["endnote-placement"]) {
            guard let p = EndnotePlacement(rawValue: v.trimmingCharacters(in: .whitespaces).lowercased()) else {
                throw ParseError.message("endnote-placement must be paragraph or document")
            }
            notesPolicy.endnote.placement = p
            flags.endnotePlacement = true
        }
        if let v = stringScalar(root["endnote-id-prefix"]) {
            notesPolicy.endnote.idPrefix = v
            flags.endnoteIdPrefix = true
        }
        if let v = stringScalar(root["endnote-mark-symbol"]) {
            notesPolicy.endnote.markSymbol = v
            flags.endnoteMarkSymbol = true
        }
        for key in ["warichu-open", "warichu-separator", "warichu-close"] {
            if let v = stringScalar(root[key]) {
                Parser.applyWarichuPreamble(key, v, notesPolicy: &notesPolicy, flags: &flags)
            }
        }
    }

    private struct BodyParseResult {
        var blocks: [Block]
        var footnotes: [Footnote]
        var endnotes: [Endnote]
    }

    private static func parseBody(
        _ lines: [String],
        bodyStartLine: Int,
        setup: PageSetup,
        profileStyle: String,
        notesPolicy: NotesPolicy,
        defaultAlign: TextAlign
    ) throws -> BodyParseResult {
        var blocks: [Block] = []
        var footnotes: [Footnote] = []
        var endnotes: [Endnote] = []
        var i = 0
        var para: [String] = []
        var pendingAlign: TextAlign? = nil
        var pendingHeadingFontPt: Double? = nil

        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

        func flushPara(align: TextAlign) throws {
            if para.isEmpty { return }
            let text = para.joined()
            para.removeAll()
            blocks.append(.paragraph(try Parser.parseInlines(text, notesPolicy: notesPolicy), align: align))
        }

        while i < lines.count {
            ParserContext.line = bodyStartLine + i
            let raw = lines[i]
            let t = trim(raw)
            if t.isEmpty {
                try flushPara(align: pendingAlign ?? defaultAlign)
                pendingAlign = nil
                i += 1
                continue
            }
            if let (k, v) = Parser.keyValue(t), let directive = try Parser.blockDirective(k, v) {
                switch directive {
                case .textAlign(let a):
                    pendingAlign = a
                case .headingFontSize(let pt):
                    pendingHeadingFontPt = pt
                }
                i += 1
                continue
            }
            if t.hasPrefix("[^"), let close = t.firstIndex(of: "]"), t[t.index(after: close)...].hasPrefix(":") {
                try flushPara(align: pendingAlign ?? defaultAlign)
                pendingAlign = nil
                let id = String(t[t.index(t.startIndex, offsetBy: 2)..<close])
                let body = String(t[t.index(close, offsetBy: 2)...]).trimmingCharacters(in: .whitespaces)
                if notesPolicy.endnote.isEndnoteDefinition(id: id) {
                    let real = notesPolicy.endnote.endnoteID(fromDefinition: id)
                    endnotes.append(Endnote(id: real, inlines: try Parser.parseInlines(body, notesPolicy: notesPolicy)))
                } else {
                    footnotes.append(Footnote(id: id, inlines: try Parser.parseInlines(body, notesPolicy: notesPolicy)))
                }
                i += 1
                continue
            }
            if let fence = try parseOpeningFence(raw) {
                try flushPara(align: pendingAlign ?? defaultAlign)
                pendingAlign = nil
                let consumed = try parseFencedBlock(
                    lines: lines,
                    start: &i,
                    opener: fence,
                    defaultAlign: defaultAlign,
                    notesPolicy: notesPolicy,
                    into: &blocks
                )
                if !consumed { i += 1 }
                continue
            }
            if t.hasPrefix("== ") {
                let sectionTitle = String(t.dropFirst(3))
                if let matter = backMatterKind(sectionTitle, profileStyle: profileStyle) {
                    try flushPara(align: pendingAlign ?? defaultAlign)
                    pendingAlign = nil
                    i += 1
                    try collectBackMatter(
                        matter, lines: lines, start: &i,
                        profileStyle: profileStyle,
                        notesPolicy: notesPolicy,
                        into: &blocks
                    )
                    continue
                }
            }
            if t.hasPrefix("== ") {
                try flushPara(align: pendingAlign ?? defaultAlign)
                let hAlign = pendingAlign ?? .left
                pendingAlign = nil
                pendingHeadingFontPt = nil
                blocks.append(.heading(level: 2, text: String(t.dropFirst(3)), align: hAlign, fontSizePt: nil))
                i += 1
                continue
            }
            if t.hasPrefix("= ") && !t.hasPrefix("== ") {
                try flushPara(align: pendingAlign ?? defaultAlign)
                let hAlign = pendingAlign ?? .left
                let hFont = pendingHeadingFontPt ?? setup.headingFontSizePt
                pendingAlign = nil
                pendingHeadingFontPt = nil
                blocks.append(.heading(level: 1, text: String(t.dropFirst(2)), align: hAlign, fontSizePt: hFont))
                i += 1
                continue
            }
            if t.hasPrefix("===") {
                throw ParseError.message("headings must be = or ==")
            }
            if t.hasPrefix("|") {
                throw ParseError.message("a root table is not allowed; put it in a bunchou-table fence")
            }
            if let list = try ParserList.parseListIfPresent(
                lines: lines,
                start: &i,
                profileStyle: profileStyle,
                notesPolicy: notesPolicy,
                defaultAlign: pendingAlign ?? defaultAlign
            ) {
                try flushPara(align: pendingAlign ?? defaultAlign)
                pendingAlign = nil
                blocks.append(.list(list))
                continue
            }
            para.append(raw)
            i += 1
        }
        try flushPara(align: pendingAlign ?? defaultAlign)
        return BodyParseResult(blocks: blocks, footnotes: footnotes, endnotes: endnotes)
    }

    private enum BackMatterKind {
        case acknowledgment, references, appendix
    }

    private static let defaultSectionAliases: [String: String] = [
        "謝辞": "acknowledgments",
        "参考文献": "references",
        "付録": "appendix",
        "Acknowledgments": "acknowledgments",
        "Acknowledgment": "acknowledgments",
        "References": "references",
        "Appendix": "appendix",
    ]

    private static func backMatterKind(_ title: String, profileStyle: String) -> BackMatterKind? {
        let aliases = ParserContext.styles.bundle(named: profileStyle)?.sectionAliases ?? [:]
        switch aliases[title] ?? defaultSectionAliases[title] {
        case "acknowledgments": return .acknowledgment
        case "references": return .references
        case "appendix": return .appendix
        default: return nil
        }
    }

    private static func collectBackMatter(
        _ kind: BackMatterKind,
        lines: [String],
        start: inout Int,
        profileStyle: String,
        notesPolicy: NotesPolicy,
        into blocks: inout [Block]
    ) throws {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

        switch kind {
        case .appendix:
            blocks.append(.appendix)
            return
        case .acknowledgment:
            var paras: [[Inline]] = []
            while start < lines.count {
                let rt = trim(lines[start])
                if rt.isEmpty {
                    start += 1
                    if !paras.isEmpty { break } else { continue }
                }
                if lineStartsNewBlock(rt, profileStyle: profileStyle) { break }
                paras.append(try Parser.parseInlines(rt, notesPolicy: notesPolicy))
                start += 1
            }
            blocks.append(.acknowledgment(paras))
        case .references:
            var refs: [[Inline]] = []
            while start < lines.count {
                let rt = trim(lines[start])
                if rt.isEmpty {
                    start += 1
                    if !refs.isEmpty { break } else { continue }
                }
                if lineStartsNewBlock(rt, profileStyle: profileStyle) { break }
                let body = rt.replacingOccurrences(of: #"^\d+[\.．]\s*"#, with: "", options: .regularExpression)
                refs.append(try Parser.parseInlines(body, notesPolicy: notesPolicy))
                start += 1
            }
            blocks.append(.references(refs))
        }
    }

    private static func lineStartsNewBlock(_ t: String, profileStyle: String) -> Bool {
        if t.hasPrefix("```") { return true }
        if t.hasPrefix("===") || t.hasPrefix("= ") || t.hasPrefix("== ") {
            if t.hasPrefix("== ") {
                let title = String(t.dropFirst(3))
                if backMatterKind(title, profileStyle: profileStyle) != nil { return true }
            }
            return true
        }
        if t.hasPrefix("[^") { return true }
        if let (k, v) = Parser.keyValue(t), (try? Parser.blockDirective(k, v)) != nil {
            return true
        }
        if ParserList.trimmedLineStartsItemizeMarker(t) { return true }
        return false
    }

    private struct FenceOpener {
        var markerLength: Int
        var kind: String
        var attrs: [String: String]
    }

    private static func parseOpeningFence(_ raw: String) throws -> FenceOpener? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("```") else { return nil }
        let indent = raw.prefix(while: { $0 == " " || $0 == "\t" }).count
        guard indent <= 3 else { return nil }
        let rest = String(trimmed.dropFirst(3))
        guard !rest.hasPrefix("`") else { return nil }
        let parts = rest.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true).map(String.init)
        guard let info = parts.first, !info.isEmpty else {
            throw ParseError.message("fence needs a kind")
        }
        var attrs: [String: String] = [:]
        if parts.count > 1 {
            attrs = parseFenceAttrs(parts[1])
        }
        return FenceOpener(markerLength: 3, kind: info, attrs: attrs)
    }

    private static func parseFenceAttrs(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for token in text.split(separator: " ", omittingEmptySubsequences: true) {
            let s = String(token)
            if let eq = s.firstIndex(of: "=") {
                let k = String(s[..<eq])
                let v = String(s[s.index(after: eq)...])
                out[k] = v
            }
        }
        return out
    }

    private static func parseFencedBlock(
        lines: [String],
        start: inout Int,
        opener: FenceOpener,
        defaultAlign: TextAlign,
        notesPolicy: NotesPolicy,
        into blocks: inout [Block]
    ) throws -> Bool {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

        let kind = opener.kind
        start += 1
        var body: [String] = []
        while start < lines.count {
            if trim(lines[start]) == "```" {
                start += 1
                break
            }
            body.append(lines[start])
            start += 1
        }

        if kind == "math" {
            let label = opener.attrs["label"]
            let source = body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            blocks.append(.displayMath(DisplayMath(source: source, label: label)))
            return true
        }

        if !knownFenceKinds.contains(kind) {
            throw ParseError.message("unknown fence: \(kind)")
        }

        let mappedKind = mapBunchouKind(kind)
        if mappedKind == "align" {
            blocks.append(contentsOf: try Parser.parseFenceBlocks(kind: "align", body: body, defaultAlign: defaultAlign))
            return true
        }
        blocks.append(try Parser.parseFence(
            kind: mappedKind,
            body: body,
            defaultAlign: defaultAlign,
            presetFields: opener.attrs
        ))
        return true
    }

    private static func mapBunchouKind(_ kind: String) -> String {
        if kind.hasPrefix("bunchou-") {
            return String(kind.dropFirst("bunchou-".count))
        }
        return kind
    }

    private static let knownFenceKinds: Set<String> = [
        "math",
        "align", "bunchou-align",
        "figure", "bunchou-figure",
        "table", "bunchou-table",
        "theorem", "bunchou-theorem",
        "lemma", "bunchou-lemma",
        "definition", "bunchou-definition",
        "proof", "bunchou-proof",
        "listing", "bunchou-listing",
        "algorithm", "bunchou-algorithm",
    ]
}
