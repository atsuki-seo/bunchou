/// JLREQ 付録 B の文字クラス。空きの正本は付録のクラス対。
public enum CharClass: Int, Sendable {
    case open = 1          // cl-01 始め括弧類
    case close = 2         // cl-02 終わり括弧類
    case hyphen = 3        // cl-03 ハイフン類
    case divide = 4        // cl-04 区切り約物
    case middle = 5        // cl-05 中点類
    case period = 6        // cl-06 句点類
    case comma = 7         // cl-07 読点類
    case inseparable = 8   // cl-08 分離禁止文字
    case iteration = 9     // cl-09 繰返し記号
    case prolonged = 10    // cl-10 長音記号
    case smallKana = 11    // cl-11 小書きの仮名
    case prefixed = 12     // cl-12 前置省略記号
    case postfixed = 13    // cl-13 後置省略記号
    case hiragana = 15     // cl-15
    case katakana = 16     // cl-16
    case ideograph = 19    // cl-19
    case western = 27      // cl-27
    case space = 0
}

public enum Classes {
    static let open = Set("‘“〈《「『【〔〖〘〝（［｛｟«".unicodeScalars)
    static let close = Set("’”〉》」』】〕〗〙〟）］｝｠»".unicodeScalars)
    static let hyphen = Set("‐〜゠–".unicodeScalars)
    static let divide = Set("？！‼⁇⁈⁉".unicodeScalars)
    static let middle = Set("・：；".unicodeScalars)
    static let period = Set("。．".unicodeScalars)
    static let comma = Set("、，".unicodeScalars)
    static let inseparable = Set("—…‥〳〴〵".unicodeScalars)
    static let iteration = Set("ヽヾゝゞ々〻".unicodeScalars)
    static let prolonged = Set("ー".unicodeScalars)
    static let smallKana = Set("ぁぃぅぇぉっゃゅょゎゕゖァィゥェォッャュョヮヵヶㇰㇱㇲㇳㇴㇵㇶㇷㇸㇹㇺㇻㇼㇽㇾㇿ".unicodeScalars)
    static let prefixed = Set("￥＄￡＃".unicodeScalars)
    static let postfixed = Set("°′″℃￠％‰ℓ".unicodeScalars)

    public static func classify(_ s: Unicode.Scalar) -> CharClass {
        if s == " " || s == "\u{3000}" { return .space }
        if open.contains(s) { return .open }
        if close.contains(s) { return .close }
        if hyphen.contains(s) { return .hyphen }
        if divide.contains(s) { return .divide }
        if middle.contains(s) { return .middle }
        if period.contains(s) { return .period }
        if comma.contains(s) { return .comma }
        if inseparable.contains(s) { return .inseparable }
        if iteration.contains(s) { return .iteration }
        if prolonged.contains(s) { return .prolonged }
        if smallKana.contains(s) { return .smallKana }
        if prefixed.contains(s) { return .prefixed }
        if postfixed.contains(s) { return .postfixed }
        let v = s.value
        if (0x3041...0x3096).contains(v) { return .hiragana }
        if (0x30A1...0x30FA).contains(v) || v == 0x30FC { return .katakana }
        if v < 0x2E80 { return .western }
        return .ideograph
    }

    public static func isWaji(_ c: CharClass) -> Bool {
        switch c {
        case .western, .space: return false
        default: return true
        }
    }

    public static func usesJapaneseFont(_ s: Unicode.Scalar) -> Bool {
        if s == "\u{3000}" || s == "\u{25A1}" { return true }
        if (0x1D400...0x1D7FF).contains(s.value) { return false }
        return isWaji(classify(s))
    }

    /// 約物の箱幅（em）。JLREQ: 句読点・括弧・中点は半角。
    public static func boxEm(_ c: CharClass) -> Double? {
        switch c {
        case .open, .close, .middle, .period, .comma: return 0.5
        default: return nil
        }
    }

    public static func glyphOffsetEm(_ c: CharClass) -> Double {
        switch c {
        case .open: return -0.5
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

    /// JLREQ 付録のクラス対。値は em。JisCore の9クラスとの差は docs に記録する。
    public static func glue(_ a: CharClass, _ b: CharClass) -> GlueSpec? {
        func br(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: w, kind: .bracket) }
        func md(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: w, kind: .middle) }
        func fx(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: 0, kind: .fixed) }

        if a == .space || b == .space { return nil }
        if a == .western && b == .western { return nil }
        if (a == .western && Classes.isWaji(b)) || (Classes.isWaji(a) && b == .western) {
            return waou
        }

        // 始め括弧の前は二分、後ろはベタ
        if b == .open && a != .open { return br(0.5) }
        if a == .open { return b == .middle ? md(0.25) : nil }

        // 終わり括弧・読点の後ろは二分、前はベタ
        if a == .close || a == .comma {
            if b == .close || b == .comma || b == .period { return nil }
            if b == .middle { return md(0.25) }
            if b == .open { return br(0.5) }
            return br(0.5)
        }

        if a == .middle {
            if b == .middle { return md(0.5) }
            return md(0.25)
        }
        if b == .middle { return md(0.25) }

        if a == .period {
            if b == .close || b == .period || b == .comma { return nil }
            if b == .middle { return GlueSpec(width: 0.75, stretch: 0, shrink: 0.25, kind: .middle) }
            return fx(0.5)
        }

        if a == .divide {
            if b == .middle { return GlueSpec(width: 0.75, stretch: 0, shrink: 0.25, kind: .middle) }
            if Classes.isWaji(b) || b == .western { return fx(0.5) }
        }

        if Classes.isWaji(a) && Classes.isWaji(b) { return kanji }
        return nil
    }

    public static func breakPenalty(prev: CharClass, next: CharClass, nextScalar: Unicode.Scalar) -> Double {
        var p = 0.0
        // 行頭禁則
        switch next {
        case .close, .period, .comma, .middle, .divide, .hyphen, .iteration, .prolonged, .smallKana:
            p = max(p, next == .smallKana ? 150 : 10000)
        default: break
        }
        if nextScalar == "ー" || nextScalar == "々" { p = max(p, 10000) }
        // 行末禁則
        if prev == .open { p = max(p, 10000) }
        return p
    }
}
