import Foundation

public enum Parser {
    public static func parse(_ source: String) throws -> Manuscript {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var setup = PageSetup()
        var title = TitleBlock()
        var bandLiterals: [PageBandLiteralKey: String] = [:]
        var blocks: [Block] = []
        var footnotes: [Footnote] = []
        var endnotes: [Endnote] = []
        var notesPolicy = NotesPolicy.standard
        var preambleFlags = PreambleFlags()
        var i = 0

        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

        while i < lines.count {
            let t = trim(lines[i])
            if t.isEmpty { i += 1; if title.title != nil || setup.columns != 1 { break } else { continue } }
            if let (k, v) = keyValue(t) {
                try applyPreamble(k, v, setup: &setup, title: &title, bandLiterals: &bandLiterals, flags: &preambleFlags, notesPolicy: &notesPolicy)
                i += 1
                continue
            }
            break
        }

        var para: [String] = []
        var pendingAlign: TextAlign? = nil
        var pendingHeadingFontPt: Double? = nil

        func flushPara(align: TextAlign) throws {
            if para.isEmpty { return }
            let text = para.joined()
            para.removeAll()
            blocks.append(.paragraph(try parseInlines(text, notesPolicy: notesPolicy), align: align))
        }

        while i < lines.count {
            let raw = lines[i]
            let t = trim(raw)
            if t.isEmpty {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                i += 1
                continue
            }
            if let (k, v) = keyValue(t), let directive = try blockDirective(k, v) {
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
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                let id = String(t[t.index(t.startIndex, offsetBy: 2)..<close])
                let body = String(t[t.index(close, offsetBy: 2)...]).trimmingCharacters(in: .whitespaces)
                if notesPolicy.endnote.isEndnoteDefinition(id: id) {
                    let real = notesPolicy.endnote.endnoteID(fromDefinition: id)
                    endnotes.append(Endnote(id: real, inlines: try parseInlines(body, notesPolicy: notesPolicy)))
                } else {
                    footnotes.append(Footnote(id: id, inlines: try parseInlines(body, notesPolicy: notesPolicy)))
                }
                i += 1
                continue
            }
            if t.hasPrefix("$$") {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                var src = String(t.dropFirst(2))
                i += 1
                if src.contains("$$") {
                    let parts = src.components(separatedBy: "$$")
                    src = parts[0]
                    let rest = parts.count > 1 ? parts[1] : ""
                    blocks.append(.displayMath(DisplayMath(source: src.trimmingCharacters(in: .whitespacesAndNewlines), label: label(in: rest))))
                    continue
                }
                var buf = src
                while i < lines.count {
                    let lt = lines[i]
                    if let r = lt.range(of: "$$") {
                        buf += "\n" + String(lt[..<r.lowerBound])
                        let rest = String(lt[r.upperBound...])
                        i += 1
                        blocks.append(.displayMath(DisplayMath(source: buf.trimmingCharacters(in: .whitespacesAndNewlines), label: label(in: rest))))
                        break
                    }
                    buf += "\n" + lt
                    i += 1
                }
                continue
            }
            if t.hasPrefix(":::") {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                let kind = String(t.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                i += 1
                var body: [String] = []
                while i < lines.count, trim(lines[i]) != ":::" {
                    body.append(lines[i])
                    i += 1
                }
                if i < lines.count { i += 1 }
                blocks.append(contentsOf: try parseFenceBlocks(kind: kind, body: body, defaultAlign: setup.defaultTextAlign))
                continue
            }
            if t == "## 謝辞" || t == "# 謝辞" {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                i += 1
                var paras: [[Inline]] = []
                while i < lines.count {
                    let rt = trim(lines[i])
                    if rt.isEmpty { i += 1; if !paras.isEmpty { break } else { continue } }
                    if rt.hasPrefix("#") || rt.hasPrefix(":::") || rt.hasPrefix("$$") { break }
                    paras.append(try parseInlines(rt))
                    i += 1
                }
                blocks.append(.acknowledgment(paras))
                continue
            }
            if t == "## 付録" || t == "# 付録" {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                blocks.append(.appendix)
                i += 1
                continue
            }
            if t == "## 参考文献" || t == "# 参考文献" {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                i += 1
                var refs: [[Inline]] = []
                while i < lines.count {
                    let rt = trim(lines[i])
                    if rt.isEmpty { i += 1; if !refs.isEmpty { break } else { continue } }
                    if rt.hasPrefix("#") || rt.hasPrefix(":::") || rt.hasPrefix("$$") { break }
                    let body = rt.replacingOccurrences(of: #"^\d+[\.．]\s*"#, with: "", options: .regularExpression)
                    refs.append(try parseInlines(body))
                    i += 1
                }
                blocks.append(.references(refs))
                continue
            }
            if t.hasPrefix("## ") {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                let hAlign = pendingAlign ?? .left
                pendingAlign = nil
                pendingHeadingFontPt = nil
                blocks.append(.heading(level: 2, text: String(t.dropFirst(3)), align: hAlign, fontSizePt: nil))
                i += 1
                continue
            }
            if t.hasPrefix("# ") {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                let hAlign = pendingAlign ?? .left
                let hFont = pendingHeadingFontPt ?? setup.headingFontSizePt
                pendingAlign = nil
                pendingHeadingFontPt = nil
                blocks.append(.heading(level: 1, text: String(t.dropFirst(2)), align: hAlign, fontSizePt: hFont))
                i += 1
                continue
            }
            if t.hasPrefix("|") {
                try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
                pendingAlign = nil
                let parsed = try readPipeTable(lines: lines, start: &i)
                blocks.append(parsed)
                continue
            }
            para.append(raw)
            i += 1
        }
        try flushPara(align: pendingAlign ?? setup.defaultTextAlign)
        return Manuscript(
            setup: setup,
            title: title,
            bandLiterals: bandLiterals,
            blocks: blocks,
            footnotes: footnotes,
            endnotes: endnotes,
            notesPolicy: notesPolicy,
            preambleFlags: preambleFlags
        )
    }

    static func keyValue(_ line: String) -> (String, String)? {
        guard let idx = line.firstIndex(of: ":") else { return nil }
        let key = String(line[..<idx]).trimmingCharacters(in: .whitespaces)
        if key.isEmpty || key.contains(" ") { return nil }
        let value = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
        return (key, value)
    }

    static func applyPreamble(
        _ key: String,
        _ value: String,
        setup: inout PageSetup,
        title: inout TitleBlock,
        bandLiterals: inout [PageBandLiteralKey: String],
        flags: inout PreambleFlags,
        notesPolicy: inout NotesPolicy
    ) throws {
        if key.hasPrefix("band-") {
            try applyBandPreamble(key, value, bandLiterals: &bandLiterals)
            return
        }
        switch key {
        case "paper": setup.paper = value; flags.paper = true
        case "columns": setup.columns = Int(value) ?? 1; flags.columns = true
        case "margin-top": setup.marginTopMM = mmValue(value); flags.marginTop = true
        case "margin-bottom": setup.marginBottomMM = mmValue(value); flags.marginBottom = true
        case "margin-left": setup.marginLeftMM = mmValue(value); flags.marginLeft = true
        case "margin-right": setup.marginRightMM = mmValue(value); flags.marginRight = true
        case "column-gap": setup.columnGapMM = mmValue(value); flags.columnGap = true
        case "title": title.title = value
        case "manuscript-type": title.manuscriptType = value
        case "author": title.authors.append(value)
        case "affiliation": title.affiliations.append(value)
        case "affiliation-en": title.englishAffiliations.append(value)
        case "title-en": title.englishTitle = value
        case "author-en": title.englishAuthors.append(value)
        case "abstract": title.abstract = value
        case "abstract-en": title.abstractEn = value
        case "keywords": title.keywords = value
        case "keywords-en": title.keywordsEn = value
        case "header", "footer":
            throw ParseError.message("header:/footer: は廃止。band-<slot>: を使う")
        case "folio":
            throw ParseError.message("folio は preamble では使えない")
        case "language":
            setup.language = value
            setup.textLayoutProfile = try TextLayoutProfileResolution.mapLanguageToken(value)
            flags.language = true
        case "style":
            setup.style = value
            flags.style = true
            if let bundle = StyleRegistry.bundle(named: value) {
                notesPolicy = bundle.notesPolicy
            }
        case "font-size": setup.fontSize = try ptValue(value, key: key)
        case "line-height": setup.lineHeight = try ptValue(value, key: key)
        case "text-align", "align":
            setup.defaultTextAlign = try parseTextAlignValue(value, key: key)
        case "heading-font-size":
            setup.headingFontSizePt = try ptValue(value, key: key)
        case "trim":
            let t = value.trimmingCharacters(in: .whitespaces).lowercased()
            guard t == "submission" || t == "final" else {
                throw ParseError.message("trim は submission か final")
            }
            setup.trim = t
            flags.trim = true
        case "endnote-placement":
            guard let p = EndnotePlacement(rawValue: value.trimmingCharacters(in: .whitespaces).lowercased()) else {
                throw ParseError.message("endnote-placement は paragraph か document")
            }
            notesPolicy.endnote.placement = p
            flags.endnotePlacement = true
        case "endnote-id-prefix":
            notesPolicy.endnote.idPrefix = value
            flags.endnoteIdPrefix = true
        case "endnote-mark-symbol":
            notesPolicy.endnote.markSymbol = value
            flags.endnoteMarkSymbol = true
        case "warichu-open", "warichu-separator", "warichu-close":
            applyWarichuPreamble(key, value, notesPolicy: &notesPolicy, flags: &flags)
        default: break
        }
    }

    static func applyBandPreamble(
        _ key: String,
        _ value: String,
        bandLiterals: inout [PageBandLiteralKey: String]
    ) throws {
        let rest = String(key.dropFirst("band-".count))
        if let at = rest.firstIndex(of: "@") {
            let slotPart = String(rest[..<at])
            let masterPart = String(rest[rest.index(after: at)...])
            guard let slot = PageBandSlot(rawValue: slotPart) else {
                throw ParseError.message("未知の page band slot: \(slotPart)")
            }
            guard let master = PageMasterName(rawValue: masterPart) else {
                throw ParseError.message("未知の page master: \(masterPart)")
            }
            bandLiterals[PageBandLiteralKey(slot: slot, master: master)] = value
            return
        }
        guard let slot = PageBandSlot(rawValue: rest) else {
            throw ParseError.message("未知の page band slot: \(rest)")
        }
        bandLiterals[PageBandLiteralKey(slot: slot, master: nil)] = value
    }

    static func applyWarichuPreamble(_ key: String, _ value: String, notesPolicy: inout NotesPolicy, flags: inout PreambleFlags) {
        switch key {
        case "warichu-open": notesPolicy.warichu.open = value
        case "warichu-separator": notesPolicy.warichu.separator = value
        case "warichu-close": notesPolicy.warichu.close = value
        default: break
        }
        flags.warichuDelimiters = true
    }

    enum BlockDirective {
        case textAlign(TextAlign)
        case headingFontSize(Double)
    }

    static func blockDirective(_ key: String, _ value: String) throws -> BlockDirective? {
        switch key {
        case "text-align", "align":
            return .textAlign(try parseTextAlignValue(value, key: key))
        case "heading-font-size":
            return .headingFontSize(try ptValue(value, key: key))
        default:
            return nil
        }
    }

    static func parseTextAlignValue(_ value: String, key: String) throws -> TextAlign {
        switch value.trimmingCharacters(in: .whitespaces).lowercased() {
        case "justify", "justified": return .justify
        case "left": return .left
        case "center", "centre", "middle": return .center
        case "right": return .right
        default:
            throw ParseError.message("\(key) は justify / left / center / right")
        }
    }

    static func mmValue(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: "mm", with: "").trimmingCharacters(in: .whitespaces)) ?? 0
    }

    static func ptValue(_ s: String, key: String) throws -> Double {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix("pt") else {
            throw ParseError.message("\(key) は正の数と pt が必要")
        }
        let number = String(trimmed.dropLast(2)).trimmingCharacters(in: .whitespaces)
        guard let value = Double(number), value.isFinite, value > 0 else {
            throw ParseError.message("\(key) は正の数と pt が必要")
        }
        return value
    }

    static func label(in rest: String) -> String? {
        let t = rest.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("{#"), let end = t.firstIndex(of: "}") else { return nil }
        return String(t[t.index(t.startIndex, offsetBy: 2)..<end])
    }

    static func parseFenceBlocks(kind: String, body: [String], defaultAlign: TextAlign) throws -> [Block] {
        if kind == "align" {
            return try parseAlignFence(body: body, defaultAlign: defaultAlign)
        }
        return [try parseFence(kind: kind, body: body, defaultAlign: defaultAlign)]
    }

    static func parseAlignFence(body: [String], defaultAlign: TextAlign) throws -> [Block] {
        var fields: [String: String] = [:]
        var rest: [String] = []
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if let (k, v) = keyValue(t) {
                fields[k] = v
                continue
            }
            rest.append(line)
        }
        let align = try parseTextAlignValue(fields["text-align"] ?? fields["align"] ?? "justify", key: "text-align")
        var blocks: [Block] = []
        var buf: [String] = []
        func flush() throws {
            if buf.isEmpty { return }
            let text = buf.joined()
            buf.removeAll()
            blocks.append(.paragraph(try parseInlines(text), align: align))
        }
        for line in rest {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                try flush()
                continue
            }
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("# ") {
                try flush()
                blocks.append(.heading(level: 1, text: String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces), align: .left, fontSizePt: nil))
                continue
            }
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("## ") {
                try flush()
                blocks.append(.heading(level: 2, text: String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces), align: .left, fontSizePt: nil))
                continue
            }
            buf.append(line)
        }
        try flush()
        return blocks
    }

    static func parseFence(kind: String, body: [String], defaultAlign: TextAlign = .justify) throws -> Block {
        var fields: [String: String] = [:]
        var rest: [String] = []
        var inTable = false
        var tableRows: [[TableCell]] = []
        var alignSpecs: [TableColumnSpec]? = nil
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("|") {
                if isTableAlignSeparator(t) {
                    alignSpecs = parseAlignSeparator(t)
                    inTable = true
                    continue
                }
                inTable = true
                tableRows.append(try parseTableRow(t))
                continue
            }
            if !inTable, let (k, v) = keyValue(t) {
                fields[k] = v
                continue
            }
            rest.append(line)
        }
        let cap = Caption(
            japanese: try parseInlines(fields["caption"] ?? ""),
            english: try parseInlines(fields["caption-en"] ?? "")
        )
        switch kind {
        case "figure":
            return .figure(FigureBlock(
                path: fields["path"] ?? "",
                diagramSource: fields["diagram"] ?? (fields["picture"] == nil ? fields["source"] : nil),
                pictureSource: fields["picture"],
                caption: cap,
                label: fields["id"] ?? fields["label"],
                span: fields["span"] == "true" || fields["columns"] == "2"
            ))
        case "table":
            let specs = parseColumnsField(fields["columns"]) ?? alignSpecs
            let rules = TableRulesStyle(rawValue: fields["rules"] ?? "rows") ?? .rows
            let span = fields["span"] == "true"
            let headerRows = max(0, Int(fields["header-rows"] ?? "1") ?? 1)
            return .table(TableBlock(columnSpecs: specs, rows: tableRows, caption: cap, label: fields["id"] ?? fields["label"], rules: rules, span: span, headerRows: headerRows))
        case "theorem":
            return .theorem(kind: .theorem, body: try parseInlines(rest.joined(separator: " ")), label: fields["id"])
        case "lemma":
            return .theorem(kind: .lemma, body: try parseInlines(rest.joined(separator: " ")), label: fields["id"])
        case "definition":
            return .theorem(kind: .definition, body: try parseInlines(rest.joined(separator: " ")), label: fields["id"])
        case "proof":
            return .theorem(kind: .proof, body: try parseInlines(rest.joined(separator: " ")), label: nil)
        case "listing":
            let highlight = (fields["highlight"] ?? "true") != "false"
            return .listing(ListingBlock(lang: fields["lang"] ?? "", caption: cap, highlight: highlight, lines: rest))
        case "algorithm":
            return .algorithm(AlgorithmBlock(caption: cap, input: fields["input"] ?? "", output: fields["output"] ?? "", lines: rest))
        default:
            return .paragraph(try parseInlines(rest.joined()), align: defaultAlign)
        }
    }

    static func matchesDelimiter(at i: Int, chars: [Character], delimiter: String) -> Bool {
        let d = Array(delimiter)
        guard i + d.count <= chars.count else { return false }
        for (j, c) in d.enumerated() where chars[i + j] != c { return false }
        return !d.isEmpty
    }

    public static func parseInlines(_ text: String, notesPolicy: NotesPolicy = .standard) throws -> [Inline] {
        var out: [Inline] = []
        var buf = ""
        let chars = Array(text)
        var i = 0
        func flush() {
            if !buf.isEmpty { out.append(.text(buf)); buf = "" }
        }
        while i < chars.count {
            if chars[i] == "《", i + 1 < chars.count, chars[i + 1] == "《" {
                flush()
                i += 2
                var inner = ""
                while i + 1 < chars.count, !(chars[i] == "》" && chars[i + 1] == "》") {
                    inner.append(chars[i]); i += 1
                }
                if i + 1 >= chars.count { throw ParseError.message("圏点の閉じがない") }
                i += 2
                out.append(.kenten(inner))
                continue
            }
            if chars[i] == "$" {
                flush()
                i += 1
                var math = ""
                while i < chars.count, chars[i] != "$" { math.append(chars[i]); i += 1 }
                if i >= chars.count { throw ParseError.message("数式の閉じがない") }
                i += 1
                out.append(.math(math))
                continue
            }
            if chars[i] == "[", i + 1 < chars.count, chars[i + 1] == "@" {
                flush()
                i += 2
                var id = ""
                while i < chars.count, chars[i] != "]" { id.append(chars[i]); i += 1 }
                if i >= chars.count { throw ParseError.message("参照の閉じがない") }
                i += 1
                out.append(.xref(id))
                continue
            }
            if chars[i] == "[" && i + 1 < chars.count && chars[i + 1] != "^" {
                var j = i + 1
                var id = ""
                while j < chars.count, chars[j] != "]" { id.append(chars[j]); j += 1 }
                if j < chars.count, !id.isEmpty, id.allSatisfy(\.isNumber) {
                    flush()
                    out.append(.citation(id))
                    i = j + 1
                    continue
                }
            }
            if chars[i] == "[" && i + 1 < chars.count && chars[i + 1] == "^" {
                flush()
                i += 2
                var id = ""
                while i < chars.count, chars[i] != "]" { id.append(chars[i]); i += 1 }
                if i >= chars.count { throw ParseError.message("合印の閉じがない") }
                i += 1
                if notesPolicy.endnote.isEndnoteDefinition(id: id) {
                    out.append(.endnoteMark(notesPolicy.endnote.endnoteID(fromDefinition: id)))
                } else {
                    out.append(.noteMark(id))
                }
                continue
            }
            if matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.open) {
                flush()
                i += notesPolicy.warichu.open.count
                var upper = ""
                while i < chars.count, !matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.separator) &&
                        !matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.close) {
                    upper.append(chars[i]); i += 1
                }
                guard matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.separator) else {
                    throw ParseError.message("割注は \(notesPolicy.warichu.open)上\(notesPolicy.warichu.separator)下\(notesPolicy.warichu.close) の形")
                }
                i += notesPolicy.warichu.separator.count
                var lower = ""
                while i < chars.count, !matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.close) {
                    lower.append(chars[i]); i += 1
                }
                guard matchesDelimiter(at: i, chars: chars, delimiter: notesPolicy.warichu.close) else {
                    throw ParseError.message("割注の閉じがない")
                }
                i += notesPolicy.warichu.close.count
                out.append(.warichu(upper: upper, lower: lower))
                continue
            }
            if chars[i] == "｜" {
                flush()
                i += 1
                var base = ""
                while i < chars.count, chars[i] != "《" { base.append(chars[i]); i += 1 }
                guard i < chars.count else { throw ParseError.message("ルビの親文字のあと《がない") }
                i += 1
                var ruby = ""
                while i < chars.count, chars[i] != "》" { ruby.append(chars[i]); i += 1 }
                if i >= chars.count { throw ParseError.message("ルビの閉じがない") }
                i += 1
                out.append(.ruby(base: base, ruby: ruby, kind: rubyKind(base: base, ruby: ruby)))
                continue
            }
            if chars[i] == "《" {
                var base = ""
                while let last = buf.last, isKanji(last) {
                    base.insert(last, at: base.startIndex)
                    buf.removeLast()
                }
                flush()
                i += 1
                var ruby = ""
                while i < chars.count, chars[i] != "》" { ruby.append(chars[i]); i += 1 }
                if i >= chars.count { throw ParseError.message("ルビの閉じがない") }
                i += 1
                if base.isEmpty { throw ParseError.message("ルビの親文字がない") }
                out.append(.ruby(base: base, ruby: ruby, kind: rubyKind(base: base, ruby: ruby)))
                continue
            }
            buf.append(chars[i])
            i += 1
        }
        flush()
        return out
    }

    static func rubyKind(base: String, ruby: String) -> RubyKind {
        if ruby.contains("|") { return .jukugo }
        if base.count == 1 { return .mono }
        return .group
    }

    static func isKanji(_ c: Character) -> Bool {
        guard let s = c.unicodeScalars.first else { return false }
        let v = s.value
        return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) || v == 0x3005
    }

    static func readPipeTable(lines: [String], start: inout Int) throws -> Block {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }
        var rows: [[TableCell]] = []
        var alignSpecs: [TableColumnSpec]? = nil
        while start < lines.count, trim(lines[start]).hasPrefix("|") {
            let t = trim(lines[start])
            if isTableAlignSeparator(t) {
                alignSpecs = parseAlignSeparator(t)
                start += 1
                continue
            }
            rows.append(try parseTableRow(t))
            start += 1
        }
        let block = TableBlock(columnSpecs: alignSpecs, rows: rows, caption: Caption(japanese: [], english: []), label: nil, rules: .rows, span: false, headerRows: 1)
        return .table(block)
    }

    static func splitTableCells(_ line: String) -> [String] {
        var cells: [String] = []
        var cur = ""
        var escaped = false
        let chars = Array(line)
        var i = 0
        if chars.first == "|" { i = 1 }
        while i < chars.count {
            let c = chars[i]
            if escaped { cur.append(c); escaped = false; i += 1; continue }
            if c == "\\", i + 1 < chars.count, chars[i + 1] == "|" { escaped = true; i += 1; continue }
            if c == "|" {
                cells.append(cur.trimmingCharacters(in: .whitespaces))
                cur = ""
                i += 1
                continue
            }
            cur.append(c)
            i += 1
        }
        if !cur.isEmpty || !cells.isEmpty {
            cells.append(cur.trimmingCharacters(in: .whitespaces))
        }
        return cells
    }

    static func isTableAlignSeparator(_ line: String) -> Bool {
        let cells = splitTableCells(line)
        guard !cells.isEmpty else { return false }
        return cells.allSatisfy { part in
            let s = part.replacingOccurrences(of: " ", with: "")
            guard s.contains("-") else { return false }
            return s.allSatisfy { $0 == "-" || $0 == ":" }
        }
    }

    static func parseAlignSeparator(_ line: String) -> [TableColumnSpec] {
        splitTableCells(line).map { part in
            let s = part.replacingOccurrences(of: " ", with: "")
            let align: TableHAlign
            if s.hasPrefix(":"), s.hasSuffix(":") { align = .center }
            else if s.hasSuffix(":") { align = .right }
            else { align = .left }
            return TableColumnSpec(align: align, width: .auto)
        }
    }

    static func parseColumnsField(_ raw: String?) -> [TableColumnSpec]? {
        guard let raw, !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return raw.split(separator: ",").map { parseColumnToken(String($0).trimmingCharacters(in: .whitespaces)) }
    }

    static func parseColumnToken(_ token: String) -> TableColumnSpec {
        let t = token.lowercased()
        if t == "l" || t == "left" { return TableColumnSpec(align: .left, width: .auto) }
        if t == "c" || t == "center" || t == "centre" { return TableColumnSpec(align: .center, width: .auto) }
        if t == "r" || t == "right" { return TableColumnSpec(align: .right, width: .auto) }
        if t == "*" || t == "flex" { return TableColumnSpec(align: .left, width: .auto) }
        if let width = parseTableMeasure(t) {
            return TableColumnSpec(align: .left, width: .fixedPt(width))
        }
        return TableColumnSpec(align: .left, width: .auto)
    }

    static func parseTableMeasure(_ token: String) -> Double? {
        if token.hasSuffix("mm"), let v = Double(token.dropLast(2)) { return v * 72.0 / 25.4 }
        if token.hasSuffix("cm"), let v = Double(token.dropLast(2)) { return v * 10 * 72.0 / 25.4 }
        if token.hasSuffix("pt"), let v = Double(token.dropLast(2)) { return v }
        return nil
    }

    static func parseTableCellContent(_ raw: String) throws -> TableCell {
        var text = raw.trimmingCharacters(in: .whitespaces)
        var colspan = 1
        var rowspan = 1
        while text.hasPrefix(">") {
            var j = text.index(after: text.startIndex)
            var digits = ""
            while j < text.endIndex, text[j].isNumber {
                digits.append(text[j])
                j = text.index(after: j)
            }
            if let n = Int(digits), n > 1 { colspan = n }
            text = String(text[j...]).trimmingCharacters(in: .whitespaces)
        }
        while text.hasPrefix("^") {
            var j = text.index(after: text.startIndex)
            var digits = ""
            while j < text.endIndex, text[j].isNumber {
                digits.append(text[j])
                j = text.index(after: j)
            }
            if let n = Int(digits), n > 1 { rowspan = n }
            text = String(text[j...]).trimmingCharacters(in: .whitespaces)
        }
        let inlines = try parseInlines(text)
        return TableCell(inlines: inlines, colspan: colspan, rowspan: rowspan)
    }

    static func parseTableRow(_ line: String) throws -> [TableCell] {
        try splitTableCells(line).map { try parseTableCellContent($0) }
    }
}
