/// JLREQ Appendix A character classes. Spacing comes from Appendix B cells.
public enum CharClass: Sendable {
    case open
    case close
    case hyphen
    case divide
    case middle
    case period
    case comma
    case inseparable
    case iteration
    case prolonged
    case smallKana
    case prefixed
    case postfixed
    case ideographicSpace
    case hiragana
    case katakana
    case mathSymbol
    case mathOperator
    case ideograph
    case referenceMark
    case ornamented
    case simpleRuby
    case jukugoRuby
    case groupedNumeral
    case unitSymbol
    case westernSpace
    case western
    case warichuOpen
    case warichuClose
    case tateChuYoko
    case space
}

public enum Classes {
    /// Compatibility punctuation used in Japanese manuscripts. Appendix A lists the UCS counterparts.
    static let compatibilityClass: [UInt32: CharClass] = [
        0xFF08: .open, 0xFF09: .close,
        0xFF3B: .open, 0xFF3D: .close,
        0xFF5B: .open, 0xFF5D: .close,
        0xFF01: .divide, 0xFF1F: .divide,
        0xFF1A: .middle, 0xFF1B: .middle,
        0xFF0E: .period, 0xFF61: .period,
        0xFF0C: .comma, 0xFF64: .comma,
        0x3001: .comma, 0x3002: .period,
        0x30FB: .middle, 0x30A0: .hyphen,
        0x30FC: .prolonged,
    ]

    /// ASCII marks that Appendix A lists in both a Japanese punctuation class and cl-27.
    /// U+0028 and U+0029 stay on the adopted Japanese bracket classes.
    static let westernRunPunctuation: Set<UInt32> = [
        0x21, 0x2C, 0x2E, 0x3A, 0x3B, 0x3F, 0x5B, 0x5D, 0x7B, 0x7D,
    ]

    public static func classify(_ s: Unicode.Scalar, japanese: Bool = true) -> CharClass {
        classify(s, japanese: japanese, prev: nil, next: nil)
    }

    public static func classify(
        _ s: Unicode.Scalar,
        japanese: Bool,
        prev: Unicode.Scalar?,
        next: Unicode.Scalar?
    ) -> CharClass {
        let base = classifyScalar(s, japanese: japanese)
        guard japanese, westernRunPunctuation.contains(s.value) else { return base }
        if japaneseLetter(prev) || japaneseLetter(next) { return base }
        if prev == nil && next == nil { return base }
        return .western
    }

    static func classifyScalar(_ s: Unicode.Scalar, japanese: Bool) -> CharClass {
        if s == " " { return japanese ? .westernSpace : .space }
        if s == "\u{3000}" { return .ideographicSpace }
        if japanese {
            if let cls = compatibilityClass[s.value] { return cls }
            if let cls = JLREQTables.punctuationClass[s.value] { return cls }
            if let cls = JLREQTables.mathClass[s.value] { return cls }
        }
        let v = s.value
        if (0x3041...0x3096).contains(v) { return .hiragana }
        if (0x30A1...0x30FA).contains(v) { return .katakana }
        if (0xFF10...0xFF19).contains(v) || (0xFF21...0xFF3A).contains(v) || (0xFF41...0xFF5A).contains(v) {
            return .ideograph
        }
        if v < 0x2E80 { return .western }
        return .ideograph
    }

    static func japaneseLetter(_ s: Unicode.Scalar?) -> Bool {
        guard let s else { return false }
        switch classifyScalar(s, japanese: true) {
        case .hiragana, .katakana, .ideograph, .smallKana, .iteration, .prolonged:
            return true
        default:
            return false
        }
    }

    public static func jlreqId(_ c: CharClass) -> String {
        JLREQTables.classId[c] ?? "cl-19"
    }

    public static func isWaji(_ c: CharClass) -> Bool {
        switch c {
        case .western, .space, .westernSpace, .groupedNumeral, .unitSymbol:
            return false
        default:
            return true
        }
    }

    public static func usesJapaneseFont(_ s: Unicode.Scalar) -> Bool {
        if s == "\u{3000}" || s == "\u{25A1}" { return true }
        if (0x1D400...0x1D7FF).contains(s.value) { return false }
        if s.value < 0x80 && s != "(" && s != ")" { return false }
        return isWaji(classify(s))
    }

    /// 約物の箱幅（em）。JLREQ: 句読点・括弧・中点は半角。ハイフン類は文字ごとに四分・二分・全角。
    public static func boxEm(_ c: CharClass, scalar: Unicode.Scalar? = nil) -> Double? {
        if c == .hyphen, let scalar {
            switch scalar.value {
            case 0x2010: return 0.25
            case 0x2013, 0x30A0: return 0.5
            case 0x301C: return 1.0
            default: break
            }
        }
        switch c {
        case .open, .close, .middle, .period, .comma, .warichuOpen, .warichuClose:
            return 0.5
        default:
            return nil
        }
    }

    public static func glyphOffsetEm(_ c: CharClass) -> Double {
        switch c {
        case .open, .warichuOpen: return -0.5
        case .middle: return -0.25
        default: return 0
        }
    }
}

public struct GlueSpec: Sendable {
    public var width: Double
    public var stretch: Double
    public var shrink: Double
    public var kind: GlueKind
}

public enum GlueKind: Sendable {
    case kanji, waou, bracket, middle, fixed, interword, ruby
}

public enum Spacing {
    public static let kanji = GlueSpec(width: 0, stretch: 0.25, shrink: 0, kind: .kanji)
    public static let waou = GlueSpec(width: 0.25, stretch: 0.25, shrink: 0.125, kind: .waou)

    public static func glue(_ a: CharClass, _ b: CharClass) -> GlueSpec? {
        if a == .space || b == .space || a == .westernSpace || b == .westernSpace { return nil }
        if a == .ideographicSpace || b == .ideographicSpace { return nil }
        if a == .western && b == .western { return nil }

        let row = Classes.jlreqId(a)
        let col = Classes.jlreqId(b)
        let cell = JLREQTables.table1[row]?[col] ?? ""
        let width = tableWidth(cell)
        let stretch = tableStretch(JLREQTables.table6[row]?[col] ?? "")
        let shrink = tableShrink(JLREQTables.table3[row]?[col] ?? "")
        if width == 0 && stretch == 0 && shrink == 0 {
            if Classes.isWaji(a) && Classes.isWaji(b) {
                let solidStretch = tableStretch(JLREQTables.table6[row]?[col] ?? "")
                return GlueSpec(width: 0, stretch: solidStretch > 0 ? solidStretch : 0.25, shrink: 0, kind: .kanji)
            }
            if (a == .western && Classes.isWaji(b)) || (Classes.isWaji(a) && b == .western) {
                return waou
            }
            return nil
        }
        let kind: GlueKind
        if a == .middle || b == .middle {
            kind = .middle
        } else if a == .open || a == .close || b == .open || b == .close || a == .period || a == .comma {
            kind = .bracket
        } else if (a == .western && Classes.isWaji(b)) || (Classes.isWaji(a) && b == .western) {
            kind = .waou
        } else {
            kind = .fixed
        }
        return GlueSpec(width: width, stretch: stretch, shrink: shrink, kind: kind)
    }

    static let kanjiNumerals: Set<UInt32> = Set("〇○零一二三四五六七八九十百千万億兆".unicodeScalars.map(\.value))

    static func isKanjiNumeral(_ s: Unicode.Scalar?) -> Bool {
        guard let s else { return false }
        return kanjiNumerals.contains(s.value)
    }

    /// Vertical kanji-numeral comma and middle-dot pairs stay solid.
    static func verticalSolidException(
        prevPrev: Unicode.Scalar?,
        prev: Unicode.Scalar?,
        current: Unicode.Scalar,
        next: Unicode.Scalar?
    ) -> Bool {
        guard let prev else { return false }
        if prev == "、", isKanjiNumeral(prevPrev), isKanjiNumeral(current) { return true }
        if isKanjiNumeral(prev), current == "・", isKanjiNumeral(next) { return true }
        if prev == "・", isKanjiNumeral(prevPrev), isKanjiNumeral(current) { return true }
        return false
    }

    public static func breakPenalty(prev: CharClass, next: CharClass, nextScalar: Unicode.Scalar) -> Double {
        var p = 0.0
        if forbidsLineStart(next) || nextScalar == "ー" || nextScalar == "々" {
            p = max(p, Breaker.infinity)
        }
        if forbidsLineEnd(prev) { p = max(p, Breaker.infinity) }
        if inseparables(prev, next) { p = max(p, Breaker.infinity) }
        return p
    }

    static func forbidsLineStart(_ next: CharClass) -> Bool {
        let cell = JLREQTables.table1["line-head"]?[Classes.jlreqId(next)] ?? ""
        if cell == "×" { return true }
        switch next {
        case .close, .period, .comma, .middle, .divide, .hyphen, .iteration, .prolonged, .smallKana, .referenceMark, .warichuOpen, .warichuClose:
            return true
        default:
            return false
        }
    }

    static func forbidsLineEnd(_ prev: CharClass) -> Bool {
        let row = Classes.jlreqId(prev)
        let cell = JLREQTables.table1[row]?["line-end"] ?? ""
        return cell == "×" || prev == .open || prev == .warichuOpen
    }

    static func inseparables(_ prev: CharClass, _ next: CharClass) -> Bool {
        let cell = JLREQTables.table2[Classes.jlreqId(prev)]?[Classes.jlreqId(next)] ?? ""
        return cell == "not" || cell == "×"
    }

    static func tableWidth(_ cell: String) -> Double {
        if cell.isEmpty || cell == "×" || cell.hasPrefix("注") { return 0 }
        if cell.contains("1/2") { return 0.5 }
        if cell.contains("1/4") { return 0.25 }
        if cell.contains("1/3") { return 1.0 / 3.0 }
        return 0
    }

    static func tableStretch(_ cell: String) -> Double {
        if cell.isEmpty || cell == "×" || cell.hasPrefix("注") { return 0 }
        if cell.contains("1/2") { return 0.5 }
        if cell.contains("1/4") { return 0.25 }
        return 0
    }

    static func tableShrink(_ cell: String) -> Double {
        if cell.isEmpty || cell == "×" || cell.hasPrefix("注") { return 0 }
        if cell.contains("-") {
            let parts = cell.split(separator: "-")
            if parts.count == 2 {
                return max(0, fraction(String(parts[0])) - fraction(String(parts[1])))
            }
        }
        if cell.contains("=") {
            let parts = cell.split(separator: "=")
            if parts.count == 2 {
                return max(0, fraction(String(parts[0])) - fraction(String(parts[1])))
            }
        }
        return fraction(cell)
    }

    static func fraction(_ raw: String) -> Double {
        let t = raw.trimmingCharacters(in: .whitespaces)
        if t == "0" { return 0 }
        if t.contains("1/2") { return 0.5 }
        if t.contains("1/4") { return 0.25 }
        if t.contains("1/8") { return 0.125 }
        if t.contains("1/3") { return 1.0 / 3.0 }
        return 0
    }
}
