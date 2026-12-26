import Foundation

public enum Parser {
    public static func parse(_ source: String) throws -> Manuscript {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var setup = PageSetup()
        var title = TitleBlock()
        var blocks: [Block] = []
        var footnotes: [Footnote] = []
        var i = 0

        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }

        while i < lines.count {
            let line = lines[i]
            let t = trim(line)
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("用紙 ") { setup.paper = String(t.dropFirst(3)); i += 1; continue }
            if t.hasPrefix("段 ") { setup.columns = Int(t.dropFirst(2).trimmingCharacters(in: .whitespaces)) ?? 1; i += 1; continue }
            if t.hasPrefix("上余白 ") { setup.marginTopMM = mm(t); i += 1; continue }
            if t.hasPrefix("下余白 ") { setup.marginBottomMM = mm(t); i += 1; continue }
            if t.hasPrefix("左余白 ") { setup.marginLeftMM = mm(t); i += 1; continue }
            if t.hasPrefix("右余白 ") { setup.marginRightMM = mm(t); i += 1; continue }
            if t.hasPrefix("段間 ") { setup.columnGapMM = mm(t); i += 1; continue }
            if t.hasPrefix("表題 ") { title.title = String(t.dropFirst(3)); i += 1; continue }
            if t.hasPrefix("著者 ") { title.authors.append(String(t.dropFirst(3))); i += 1; continue }
            if t.hasPrefix("所属 ") { title.affiliations.append(String(t.dropFirst(3))); i += 1; continue }
            if t.hasPrefix("英文表題 ") { title.englishTitle = String(t.dropFirst(5)); i += 1; continue }
            if t.hasPrefix("英文著者 ") { title.englishAuthors.append(String(t.dropFirst(5))); i += 1; continue }
            break
        }

        var para: [String] = []
        func flushPara() throws {
            if para.isEmpty { return }
            let text = para.joined()
            para.removeAll()
            blocks.append(.paragraph(try parseInlines(text)))
        }

        while i < lines.count {
            let raw = lines[i]
            let t = trim(raw)
            if t.isEmpty {
                try flushPara()
                i += 1
                continue
            }
            if t.hasPrefix("[^"), let close = t.firstIndex(of: "]"), t[t.index(after: close)...].hasPrefix(":") {
                try flushPara()
                let id = String(t[t.index(t.startIndex, offsetBy: 2)..<close])
                let body = String(t[t.index(close, offsetBy: 2)...]).trimmingCharacters(in: .whitespaces)
                footnotes.append(Footnote(id: id, inlines: try parseInlines(body)))
                i += 1
                continue
            }
            if t == "改段" {
                try flushPara()
                blocks.append(.columnBreak)
                i += 1
                continue
            }
            if t.hasPrefix("図 ") {
                try flushPara()
                let rest = String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                let parts = rest.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
                let path = parts.isEmpty ? "" : String(parts[0])
                let caption = parts.count > 1 ? String(parts[1]) : ""
                blocks.append(.figure(path: path, caption: try parseInlines(caption)))
                i += 1
                continue
            }
            if t.hasPrefix("数式 ") {
                try flushPara()
                blocks.append(.displayMath(String(t.dropFirst(3))))
                i += 1
                continue
            }
            if t == "参考文献" {
                try flushPara()
                i += 1
                var refs: [[Inline]] = []
                while i < lines.count {
                    let rt = trim(lines[i])
                    if rt.isEmpty { i += 1; if !refs.isEmpty { break } else { continue } }
                    if rt.hasPrefix("# ") || rt.hasPrefix("図 ") || rt.hasPrefix("数式 ") || rt == "参考文献" { break }
                    let body = rt.replacingOccurrences(of: #"^\d+[\.．]\s*"#, with: "", options: .regularExpression)
                    refs.append(try parseInlines(body))
                    i += 1
                }
                blocks.append(.references(refs))
                continue
            }
            if t.hasPrefix("# ") {
                try flushPara()
                blocks.append(.heading(String(t.dropFirst(2))))
                i += 1
                continue
            }
            if t.hasPrefix("|") {
                try flushPara()
                var rows: [[[Inline]]] = []
                while i < lines.count, trim(lines[i]).hasPrefix("|") {
                    rows.append(try parseTableRow(trim(lines[i])))
                    i += 1
                }
                blocks.append(.table(rows: rows))
                continue
            }
            para.append(raw)
            i += 1
        }
        try flushPara()
        return Manuscript(setup: setup, title: title, blocks: blocks, footnotes: footnotes)
    }

    static func mm(_ line: String) -> Double {
        let parts = line.split(separator: " ")
        guard let last = parts.last else { return 0 }
        let n = last.replacingOccurrences(of: "mm", with: "")
        return Double(n) ?? 0
    }

    public static func parseInlines(_ text: String) throws -> [Inline] {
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
            if chars[i] == "[" && i + 1 < chars.count && chars[i + 1] != "^" {
                // 参考文献の合印 [1]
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
                out.append(.noteMark(id))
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
                // 漢字の直後のルビ。範囲は直前の漢字列。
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
        // 一字ずつ読みが続くモノルビは呼び出し側で分割済み。残りはグループ。
        return .group
    }

    static func isKanji(_ c: Character) -> Bool {
        guard let s = c.unicodeScalars.first else { return false }
        let v = s.value
        return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) || v == 0x3005
    }

    static func parseTableRow(_ line: String) throws -> [[Inline]] {
        var cells: [String] = []
        var cur = ""
        var escaped = false
        let chars = Array(line)
        var i = 0
        if chars.first == "|" { i = 1 }
        while i < chars.count {
            let c = chars[i]
            if escaped { cur.append(c); escaped = false; i += 1; continue }
            if c == "\\" { escaped = true; i += 1; continue }
            if c == "|" {
                cells.append(cur.trimmingCharacters(in: .whitespaces))
                cur = ""
                i += 1
                continue
            }
            cur.append(c)
            i += 1
        }
        if !cur.trimmingCharacters(in: .whitespaces).isEmpty {
            cells.append(cur.trimmingCharacters(in: .whitespaces))
        }
        return try cells.map { try parseInlines($0) }
    }
}
