enum Highlight {
    struct Span { var text: String; var color: (Double, Double, Double)? }
    static let keywords: Set<String> = ["func", "let", "var", "if", "else", "for", "while", "return", "in", "switch", "case", "import", "struct", "enum", "class", "true", "false", "nil"]

    static func spans(_ line: String, lang: String) -> [Span] {
        _ = lang
        var out: [Span] = []
        var cur = ""
        var i = line.startIndex
        func flush(_ color: (Double, Double, Double)?) {
            if !cur.isEmpty { out.append(Span(text: cur, color: color)); cur = "" }
        }
        while i < line.endIndex {
            let c = line[i]
            if c == "\"" {
                flush(nil)
                var s = "\""
                i = line.index(after: i)
                while i < line.endIndex {
                    s.append(line[i])
                    if line[i] == "\"" { i = line.index(after: i); break }
                    i = line.index(after: i)
                }
                out.append(Span(text: s, color: (0.1, 0.45, 0.2)))
                continue
            }
            if c.isLetter || c == "_" {
                flush(nil)
                var w = ""
                while i < line.endIndex, line[i].isLetter || line[i].isNumber || line[i] == "_" {
                    w.append(line[i]); i = line.index(after: i)
                }
                out.append(Span(text: w, color: keywords.contains(w) ? (0.15, 0.2, 0.65) : nil))
                continue
            }
            cur.append(c)
            i = line.index(after: i)
        }
        flush(nil)
        return out
    }
}
