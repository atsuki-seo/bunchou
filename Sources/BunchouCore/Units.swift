/// 判断単位。試作の比較対象。
public enum DecisionUnit: String, Sendable {
    case character
    case scalar
    case shapedCluster
}

public enum UnitProbe {
    /// 比較用の文字列を、指定した単位で分割する。
    public static func split(_ text: String, unit: DecisionUnit) -> [String] {
        switch unit {
        case .character:
            return text.map { String($0) }
        case .scalar:
            return text.unicodeScalars.map { String($0) }
        case .shapedCluster:
            // シェイピング後のクラスタは、ここではスカラー列に ZWJ・結合文字・異体字セレクタを直前へ付ける。
            var out: [String] = []
            var current = ""
            for s in text.unicodeScalars {
                let v = s.value
                let combining = (v >= 0x0300 && v <= 0x036F)
                    || (v >= 0xFE00 && v <= 0xFE0F)
                    || (v >= 0xE0100 && v <= 0xE01EF)
                    || v == 0x200D
                    || v == 0x200C
                if combining, !current.isEmpty {
                    current.unicodeScalars.append(s)
                } else if v == 0x200D {
                    current.unicodeScalars.append(s)
                } else {
                    if !current.isEmpty { out.append(current) }
                    current = String(s)
                }
            }
            if !current.isEmpty { out.append(current) }
            // ZWJ の直後は同じクラスタへ入れる
            var merged: [String] = []
            var i = 0
            while i < out.count {
                var piece = out[i]
                while piece.unicodeScalars.last?.value == 0x200D, i + 1 < out.count {
                    i += 1
                    piece += out[i]
                }
                merged.append(piece)
                i += 1
            }
            return merged
        }
    }
}
