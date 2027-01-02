import Foundation

/// Owns the manuscript label map, rewrites inline-bearing sites, and fails closed on bad refs.
enum RefResolver {
    static func resolve(_ ms: Manuscript, styles: StyleCatalog) throws -> Manuscript {
        var map: [String: String] = [:]
        var eq = 0, fig = 0, tbl = 0, alg = 0, lst = 0, thm = 0
        var sec = 0
        var sectionThm = 0, sectionLem = 0, sectionDef = 0
        let theoremRules = styles.resolvedBundle(for: ms.setup.style)?.theoremRules
        let perSection = theoremRules?.perSection == true

        func register(_ label: String?, as text: String) throws {
            guard let label, !label.isEmpty else { return }
            if map[label] != nil {
                throw ParseError.message("duplicate label: \(label)")
            }
            map[label] = text
        }

        try collectLabels(
            ms.blocks,
            mapRegister: { label, text in try register(label, as: text) },
            eq: &eq, fig: &fig, tbl: &tbl, alg: &alg, lst: &lst, thm: &thm,
            sec: &sec, sectionThm: &sectionThm, sectionLem: &sectionLem, sectionDef: &sectionDef,
            theoremRules: theoremRules, perSection: perSection
        )

        let refCount = referenceCount(ms.blocks)
        let blocks = try ms.blocks.map { try rewriteBlock($0, map: map, refCount: refCount) }
        let footnotes = try ms.footnotes.map { note in
            Footnote(id: note.id, inlines: try rewrite(note.inlines, map: map, refCount: refCount))
        }
        let endnotes = try ms.endnotes.map { note in
            Endnote(id: note.id, inlines: try rewrite(note.inlines, map: map, refCount: refCount))
        }
        return Manuscript(
            setup: ms.setup,
            title: ms.title,
            bandLiterals: ms.bandLiterals,
            blocks: blocks,
            footnotes: footnotes,
            endnotes: endnotes,
            notesPolicy: ms.notesPolicy,
            preambleFlags: ms.preambleFlags
        )
    }

    static func resolveFigurePaths(_ ms: Manuscript) throws -> Manuscript {
        var blocks: [Block] = []
        for block in ms.blocks {
            blocks.append(try resolveFigurePaths(in: block))
        }
        var copy = ms
        copy.blocks = blocks
        return copy
    }

    private static func resolveFigurePaths(in block: Block) throws -> Block {
        switch block {
        case .figure(var fig):
            try validateFigure(&fig)
            return .figure(fig)
        case .list(var list):
            list.items = try list.items.map { item in
                var copy = item
                copy.blocks = try item.blocks.map { try resolveFigurePaths(in: $0) }
                return copy
            }
            return .list(list)
        default:
            return block
        }
    }

    private static func validateFigure(_ fig: inout FigureBlock) throws {
        let path = fig.path.trimmingCharacters(in: .whitespacesAndNewlines)
        let picture = fig.pictureSource?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let diagram = fig.diagramSource?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let uml = fig.umlSource?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let mermaid = fig.mermaidSource?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if path.isEmpty && picture.isEmpty && diagram.isEmpty && uml.isEmpty && mermaid.isEmpty {
            throw ParseError.message("figure path is missing")
        }
        if !picture.isEmpty || !diagram.isEmpty || !uml.isEmpty || !mermaid.isEmpty {
            return
        }
        guard let resolved = ResourceLocator.resolve(path) else {
            throw ParseError.message("figure path not found: \(path)")
        }
        fig.path = resolved
    }

    private static func collectLabels(
        _ blocks: [Block],
        mapRegister: (String?, String) throws -> Void,
        eq: inout Int, fig: inout Int, tbl: inout Int, alg: inout Int, lst: inout Int, thm: inout Int,
        sec: inout Int, sectionThm: inout Int, sectionLem: inout Int, sectionDef: inout Int,
        theoremRules: TheoremRules?, perSection: Bool
    ) throws {
        for block in blocks {
            switch block {
            case .heading(let level, _, _, _):
                if level == 1 {
                    sec += 1
                    sectionThm = 0; sectionLem = 0; sectionDef = 0
                }
            case .displayMath(let dm):
                eq += 1
                try mapRegister(dm.label, "式 (\(eq))")
            case .figure(let f):
                fig += 1
                try mapRegister(f.label, "図 \(fig)")
            case .table(let t):
                tbl += 1
                try mapRegister(t.label, "表 \(tbl)")
            case .algorithm(let a):
                alg += 1
                try mapRegister(a.label, "Alg. \(alg)")
            case .listing(let listing):
                lst += 1
                try mapRegister(listing.label, "リスト\(lst)")
            case .theorem(let kind, _, let label):
                if kind != .proof {
                    thm += 1
                    if let theoremRules {
                        let n: Int
                        if perSection {
                            switch kind {
                            case .theorem: sectionThm += 1; n = sectionThm
                            case .lemma: sectionLem += 1; n = sectionLem
                            case .definition: sectionDef += 1; n = sectionDef
                            case .proof: n = 0
                            }
                        } else {
                            n = thm
                        }
                        try mapRegister(label, theoremRules.xrefLabel(kind: kind, section: sec, index: n))
                    } else {
                        try mapRegister(label, "")
                    }
                }
            case .list(let list):
                for item in list.items {
                    try collectLabels(
                        item.blocks,
                        mapRegister: mapRegister,
                        eq: &eq, fig: &fig, tbl: &tbl, alg: &alg, lst: &lst, thm: &thm,
                        sec: &sec, sectionThm: &sectionThm, sectionLem: &sectionLem, sectionDef: &sectionDef,
                        theoremRules: theoremRules, perSection: perSection
                    )
                }
            default:
                break
            }
        }
    }

    private static func referenceCount(_ blocks: [Block]) -> Int {
        var count = 0
        for block in blocks {
            switch block {
            case .references(let refs):
                count += refs.count
            case .list(let list):
                for item in list.items {
                    count += referenceCount(item.blocks)
                }
            default:
                break
            }
        }
        return count
    }

    private static func rewrite(_ inlines: [Inline], map: [String: String], refCount: Int) throws -> [Inline] {
        try inlines.map { inline in
            switch inline {
            case .xref(let id):
                guard let text = map[id], !text.isEmpty else {
                    throw ParseError.message("undefined reference: \(id)")
                }
                return .text(text)
            case .citation(let id):
                let n = Int(id) ?? 0
                if n < 1 || n > refCount {
                    throw ParseError.message("undefined citation: [\(id)]")
                }
                return inline
            default:
                return inline
            }
        }
    }

    private static func rewriteCaption(_ caption: Caption, map: [String: String], refCount: Int) throws -> Caption {
        Caption(
            japanese: try rewrite(caption.japanese, map: map, refCount: refCount),
            english: try rewrite(caption.english, map: map, refCount: refCount)
        )
    }

    private static func rewriteHeading(_ text: String, map: [String: String], refCount: Int) throws -> String {
        var out = ""
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            if chars[i] == "[", i + 1 < chars.count, chars[i + 1] == "@" {
                i += 2
                var id = ""
                while i < chars.count, chars[i] != "]" {
                    id.append(chars[i])
                    i += 1
                }
                if i < chars.count { i += 1 }
                guard let resolved = map[id], !resolved.isEmpty else {
                    throw ParseError.message("undefined reference: \(id)")
                }
                out += resolved
                continue
            }
            if chars[i] == "[", i + 1 < chars.count, chars[i + 1] != "^" {
                var j = i + 1
                var id = ""
                while j < chars.count, chars[j] != "]" {
                    id.append(chars[j])
                    j += 1
                }
                if j < chars.count, !id.isEmpty, id.allSatisfy(\.isNumber) {
                    let n = Int(id) ?? 0
                    if n < 1 || n > refCount {
                        throw ParseError.message("undefined citation: [\(id)]")
                    }
                    out += "[\(id)]"
                    i = j + 1
                    continue
                }
            }
            out.append(chars[i])
            i += 1
        }
        return out
    }

    private static func rewriteBlock(_ block: Block, map: [String: String], refCount: Int) throws -> Block {
        switch block {
        case .heading(let level, let text, let align, let fontSizePt):
            return .heading(
                level: level,
                text: try rewriteHeading(text, map: map, refCount: refCount),
                align: align,
                fontSizePt: fontSizePt
            )
        case .paragraph(let inlines, let align):
            return .paragraph(try rewrite(inlines, map: map, refCount: refCount), align: align)
        case .theorem(let kind, let body, let label):
            return .theorem(kind: kind, body: try rewrite(body, map: map, refCount: refCount), label: label)
        case .acknowledgment(let paras):
            return .acknowledgment(try paras.map { try rewrite($0, map: map, refCount: refCount) })
        case .list(let list):
            return .list(try rewriteList(list, map: map, refCount: refCount))
        case .figure(var fig):
            fig.caption = try rewriteCaption(fig.caption, map: map, refCount: refCount)
            return .figure(fig)
        case .table(var table):
            table.caption = try rewriteCaption(table.caption, map: map, refCount: refCount)
            table.rows = try table.rows.map { row in
                try row.map { cell in
                    var copy = cell
                    copy.inlines = try rewrite(cell.inlines, map: map, refCount: refCount)
                    return copy
                }
            }
            return .table(table)
        case .listing(var listing):
            listing.caption = try rewriteCaption(listing.caption, map: map, refCount: refCount)
            return .listing(listing)
        case .algorithm(var alg):
            alg.caption = try rewriteCaption(alg.caption, map: map, refCount: refCount)
            return .algorithm(alg)
        case .references(let refs):
            return .references(try refs.map { try rewrite($0, map: map, refCount: refCount) })
        default:
            return block
        }
    }

    private static func rewriteList(_ list: ListBlock, map: [String: String], refCount: Int) throws -> ListBlock {
        ListBlock(
            kind: list.kind,
            tightness: list.tightness,
            items: try list.items.map { item in
                let marker: ListMarker
                if case .term(let term) = item.marker {
                    marker = .term(try rewrite(term, map: map, refCount: refCount))
                } else {
                    marker = item.marker
                }
                return ListItem(
                    marker: marker,
                    blocks: try item.blocks.map { try rewriteBlock($0, map: map, refCount: refCount) }
                )
            }
        )
    }
}
