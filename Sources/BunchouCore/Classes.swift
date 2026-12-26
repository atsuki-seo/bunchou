/// JLREQ 付録 B の文字クラス。空きの正本は付録のクラス対。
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
    case hiragana
    case katakana
    case ideograph
    case western
    case space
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
        let halfEm = 0.5
        let quarterEm = 0.25
        func br(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: w, kind: .bracket) }
        func md(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: w, kind: .middle) }
        func fx(_ w: Double) -> GlueSpec { GlueSpec(width: w, stretch: 0, shrink: 0, kind: .fixed) }

        if a == .space || b == .space { return nil }
        if a == .western && b == .western { return nil }
        if (a == .western && Classes.isWaji(b)) || (Classes.isWaji(a) && b == .western) {
            return waou
        }

        if b == .open && a != .open { return br(halfEm) }
        if a == .open { return b == .middle ? md(quarterEm) : nil }

        if a == .close || a == .comma {
            if b == .close || b == .comma || b == .period { return nil }
            if b == .middle { return md(quarterEm) }
            if b == .open { return br(halfEm) }
            return br(halfEm)
        }

        if a == .middle {
            if b == .middle { return md(halfEm) }
            return md(quarterEm)
        }
        if b == .middle { return md(quarterEm) }

        if a == .period {
            if b == .close || b == .period || b == .comma { return nil }
            if b == .middle { return GlueSpec(width: halfEm + quarterEm, stretch: 0, shrink: quarterEm, kind: .middle) }
            return fx(halfEm)
        }

        if a == .divide {
            if b == .middle { return GlueSpec(width: halfEm + quarterEm, stretch: 0, shrink: quarterEm, kind: .middle) }
            if Classes.isWaji(b) || b == .western { return fx(halfEm) }
        }

        if Classes.isWaji(a) && Classes.isWaji(b) { return kanji }
        return nil
    }

    public static func breakPenalty(prev: CharClass, next: CharClass, nextScalar: Unicode.Scalar) -> Double {
        var p = 0.0
        if forbidsLineStart(next) || nextScalar == "ー" || nextScalar == "々" {
            p = max(p, next == .smallKana ? 150 : Breaker.infinity)
        }
        if forbidsLineEnd(prev) { p = max(p, Breaker.infinity) }
        return p
    }

    static func forbidsLineStart(_ next: CharClass) -> Bool {
        switch next {
        case .close, .period, .comma, .middle, .divide, .hyphen, .iteration, .prolonged, .smallKana:
            return true
        default:
            return false
        }
    }

    static func forbidsLineEnd(_ prev: CharClass) -> Bool {
        prev == .open
    }
}
