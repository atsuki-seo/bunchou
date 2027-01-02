import Foundation

enum ParserList {
    private static func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

    private static func leadingSpaces(_ raw: String) -> Int {
        raw.prefix(while: { $0 == " " }).count
    }

    static func trimmedLineStartsListMarker(_ t: String) -> Bool {
        itemizeBody(t) != nil || enumerateBody(t) != nil
    }

    static func trimmedLineStartsItemizeMarker(_ t: String) -> Bool {
        itemizeBody(t) != nil
    }

    static func probeDescriptionList(lines: [String], at i: Int, profileStyle: String) -> Bool {
        guard i + 1 < lines.count else { return false }
        let term = trim(lines[i])
        guard !term.isEmpty, !isStructuralLine(term, profileStyle: profileStyle) else { return false }
        if trimmedLineStartsListMarker(term) { return false }
        return trim(lines[i + 1]).hasPrefix(": ")
    }

    static func parseListIfPresent(
        lines: [String],
        start: inout Int,
        profileStyle: String,
        notesPolicy: NotesPolicy,
        defaultAlign: TextAlign
    ) throws -> ListBlock? {
        let i = start
        guard i < lines.count else { return nil }
        let kind: ListKind
        if itemizeBody(trim(lines[i])) != nil {
            kind = .itemize
        } else if enumerateBody(trim(lines[i])) != nil {
            kind = .enumerate
        } else if probeDescriptionList(lines: lines, at: i, profileStyle: profileStyle) {
            kind = .description
        } else {
            return nil
        }
        return try parseList(
            lines: lines,
            start: &start,
            kind: kind,
            depth: 0,
            listBaseIndent: leadingSpaces(lines[i]),
            profileStyle: profileStyle,
            notesPolicy: notesPolicy,
            defaultAlign: defaultAlign
        )
    }

    private static func isStructuralLine(_ t: String, profileStyle: String) -> Bool {
        if t.hasPrefix("```") || t.hasPrefix("|") { return true }
        if t.hasPrefix("= ") || t.hasPrefix("== ") { return true }
        if t.hasPrefix("[^") { return true }
        if let (k, v) = Parser.keyValue(t), (try? Parser.blockDirective(k, v)) != nil { return true }
        return false
    }

    private static func itemizeBody(_ t: String) -> String? {
        guard t.count >= 2 else { return nil }
        let first = t[t.startIndex]
        guard first == "-" || first == "*" || first == "+" else { return nil }
        guard t[t.index(after: t.startIndex)] == " " else { return nil }
        if t.count == 2 { return "" }
        return String(t.dropFirst(2))
    }

    private static func enumerateBody(_ t: String) -> (Int, String)? {
        var i = t.startIndex
        var digits = ""
        while i < t.endIndex, t[i].isNumber {
            digits.append(t[i])
            i = t.index(after: i)
        }
        guard !digits.isEmpty, let ord = Int(digits), i < t.endIndex else { return nil }
        let dot = t[i]
        guard dot == "." || dot == "．" else { return nil }
        i = t.index(after: i)
        guard i < t.endIndex, t[i] == " " else { return nil }
        let body = String(t[t.index(after: i)...])
        return (ord, body)
    }

    private static func expectedItemIndent(listBaseIndent: Int, depth: Int) -> Int {
        listBaseIndent + depth * 2
    }

    private static func parseList(
        lines: [String],
        start: inout Int,
        kind: ListKind,
        depth: Int,
        listBaseIndent: Int,
        profileStyle: String,
        notesPolicy: NotesPolicy,
        defaultAlign: TextAlign
    ) throws -> ListBlock {
        let itemIndent = expectedItemIndent(listBaseIndent: listBaseIndent, depth: depth)
        var items: [ListItem] = []
        var loose = false

        while start < lines.count {
            let raw = lines[start]
            let t = trim(raw)

            if t.isEmpty {
                guard !items.isEmpty else { break }
                let peek = peekNonBlank(lines, from: start + 1)
                guard let peek else { start = lines.count; break }
                let (peekIdx, peekRaw, peekT) = peek
                let peekIndent = leadingSpaces(peekRaw)
                if peekIndent < itemIndent || isStructuralLine(peekT, profileStyle: profileStyle) {
                    start = peekIdx
                    break
                }
                if matchesItem(peekRaw, peekT, kind: kind, itemIndent: itemIndent, lines: lines, at: peekIdx, profileStyle: profileStyle) {
                    loose = true
                    start += 1
                    continue
                }
                if continuationBelongsToItem(lines: lines, at: peekIdx, itemIndent: itemIndent, kind: kind, depth: depth, listBaseIndent: listBaseIndent, profileStyle: profileStyle) {
                    loose = true
                    start += 1
                    try appendContinuationParagraph(
                        lines: lines, start: &start, items: &items,
                        notesPolicy: notesPolicy, defaultAlign: defaultAlign,
                        minIndent: itemIndent + 2
                    )
                    continue
                }
                start = peekIdx
                break
            }

            let indent = leadingSpaces(raw)
            if indent < itemIndent || isStructuralLine(t, profileStyle: profileStyle) { break }

            if indent == expectedItemIndent(listBaseIndent: listBaseIndent, depth: depth + 1),
               listKindAt(lines: lines, at: start, profileStyle: profileStyle) != nil {
                guard !items.isEmpty else { break }
                let childKind = listKindAt(lines: lines, at: start, profileStyle: profileStyle)!
                let nested = try parseList(
                    lines: lines, start: &start, kind: childKind, depth: depth + 1,
                    listBaseIndent: listBaseIndent, profileStyle: profileStyle,
                    notesPolicy: notesPolicy, defaultAlign: defaultAlign
                )
                items[items.count - 1].blocks.append(.list(nested))
                continue
            }

            guard matchesItem(raw, t, kind: kind, itemIndent: itemIndent, lines: lines, at: start, profileStyle: profileStyle) else {
                break
            }

            let item = try parseOneItem(
                lines: lines, start: &start, kind: kind, depth: depth,
                listBaseIndent: listBaseIndent, profileStyle: profileStyle,
                notesPolicy: notesPolicy, defaultAlign: defaultAlign
            )
            items.append(item)
        }

        if items.isEmpty {
            throw ParseError.message("empty list")
        }
        return ListBlock(kind: kind, tightness: loose ? .loose : .tight, items: items)
    }

    private static func listKindAt(lines: [String], at i: Int, profileStyle: String) -> ListKind? {
        let t = trim(lines[i])
        if itemizeBody(t) != nil { return .itemize }
        if enumerateBody(t) != nil { return .enumerate }
        if probeDescriptionList(lines: lines, at: i, profileStyle: profileStyle) { return .description }
        return nil
    }

    private static func matchesItem(
        _ raw: String,
        _ t: String,
        kind: ListKind,
        itemIndent: Int,
        lines: [String],
        at i: Int,
        profileStyle: String
    ) -> Bool {
        guard leadingSpaces(raw) == itemIndent else { return false }
        switch kind {
        case .itemize: return itemizeBody(t) != nil
        case .enumerate: return enumerateBody(t) != nil
        case .description: return probeDescriptionList(lines: lines, at: i, profileStyle: profileStyle)
        }
    }

    private static func parseOneItem(
        lines: [String],
        start: inout Int,
        kind: ListKind,
        depth: Int,
        listBaseIndent: Int,
        profileStyle: String,
        notesPolicy: NotesPolicy,
        defaultAlign: TextAlign
    ) throws -> ListItem {
        let itemIndent = expectedItemIndent(listBaseIndent: listBaseIndent, depth: depth)
        let raw = lines[start]
        let t = trim(raw)
        let marker: ListMarker
        var body: [Inline]

        switch kind {
        case .itemize:
            marker = .bullet
            body = try Parser.parseInlines(itemizeBody(t) ?? "", notesPolicy: notesPolicy)
            start += 1
        case .enumerate:
            let (ord, text) = enumerateBody(t)!
            marker = .ordinal(ord)
            body = try Parser.parseInlines(text, notesPolicy: notesPolicy)
            start += 1
        case .description:
            marker = .term(try Parser.parseInlines(t, notesPolicy: notesPolicy))
            start += 1
            guard start < lines.count, trim(lines[start]).hasPrefix(": ") else {
                throw ParseError.message("description list is missing a : line")
            }
            let def = String(trim(lines[start]).dropFirst(2))
            body = try Parser.parseInlines(def, notesPolicy: notesPolicy)
            start += 1
        }

        var blocks: [Block] = [.paragraph(body, align: defaultAlign)]
        let contentMinIndent = itemIndent + markerColumnChars(kind: kind, t: t)

        while start < lines.count {
            let tailRaw = lines[start]
            let tailT = trim(tailRaw)
            if tailT.isEmpty { break }
            let tailIndent = leadingSpaces(tailRaw)
            if tailIndent < itemIndent { break }
            if matchesItem(tailRaw, tailT, kind: kind, itemIndent: itemIndent, lines: lines, at: start, profileStyle: profileStyle) {
                break
            }
            if tailIndent == expectedItemIndent(listBaseIndent: listBaseIndent, depth: depth + 1),
               listKindAt(lines: lines, at: start, profileStyle: profileStyle) != nil {
                let childKind = listKindAt(lines: lines, at: start, profileStyle: profileStyle)!
                let nested = try parseList(
                    lines: lines, start: &start, kind: childKind, depth: depth + 1,
                    listBaseIndent: listBaseIndent, profileStyle: profileStyle,
                    notesPolicy: notesPolicy, defaultAlign: defaultAlign
                )
                blocks.append(.list(nested))
                continue
            }
            if tailIndent >= contentMinIndent {
                let stripped = String(tailRaw.dropFirst(contentMinIndent))
                blocks.append(.paragraph(try Parser.parseInlines(trim(stripped), notesPolicy: notesPolicy), align: defaultAlign))
                start += 1
                continue
            }
            break
        }

        return ListItem(marker: marker, blocks: blocks)
    }

    private static func markerColumnChars(kind: ListKind, t: String) -> Int {
        switch kind {
        case .itemize:
            if itemizeBody(t) != nil { return 2 }
            return 2
        case .enumerate:
            var i = t.startIndex
            while i < t.endIndex, t[i].isNumber { i = t.index(after: i) }
            if i < t.endIndex, (t[i] == "." || t[i] == "．"), t.index(after: i) < t.endIndex, t[t.index(after: i)] == " " {
                return t.distance(from: t.startIndex, to: t.index(after: i)) + 2
            }
            return 3
        case .description:
            return 0
        }
    }

    private static func peekNonBlank(_ lines: [String], from: Int) -> (Int, String, String)? {
        var j = from
        while j < lines.count {
            if !trim(lines[j]).isEmpty {
                return (j, lines[j], trim(lines[j]))
            }
            j += 1
        }
        return nil
    }

    private static func continuationBelongsToItem(
        lines: [String],
        at j: Int,
        itemIndent: Int,
        kind: ListKind,
        depth: Int,
        listBaseIndent: Int,
        profileStyle: String
    ) -> Bool {
        let raw = lines[j]
        let t = trim(raw)
        let indent = leadingSpaces(raw)
        let minCol = itemIndent + 2
        guard indent >= minCol else { return false }
        if matchesItem(raw, t, kind: kind, itemIndent: itemIndent, lines: lines, at: j, profileStyle: profileStyle) {
            return false
        }
        if isStructuralLine(t, profileStyle: profileStyle) { return false }
        if indent == expectedItemIndent(listBaseIndent: listBaseIndent, depth: depth + 1),
           listKindAt(lines: lines, at: j, profileStyle: profileStyle) != nil {
            return false
        }
        return true
    }

    private static func appendContinuationParagraph(
        lines: [String],
        start: inout Int,
        items: inout [ListItem],
        notesPolicy: NotesPolicy,
        defaultAlign: TextAlign,
        minIndent: Int
    ) throws {
        guard !items.isEmpty, start < lines.count else { return }
        let raw = lines[start]
        let text = trim(String(raw.dropFirst(min(leadingSpaces(raw), minIndent))))
        items[items.count - 1].blocks.append(.paragraph(try Parser.parseInlines(text, notesPolicy: notesPolicy), align: defaultAlign))
        start += 1
    }
}