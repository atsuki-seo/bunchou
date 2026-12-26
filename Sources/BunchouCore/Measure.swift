import CFont
import Foundation

public protocol TextMeasuring: Sendable {
    func advance(of scalar: Unicode.Scalar, size: Double) -> Double
    func glyphIndex(of scalar: Unicode.Scalar) -> Int
}

/// 記録済みの送り。同じ値なら環境で改行位置が変わらない。
public struct RecordedMeasurer: TextMeasuring {
    public var size: Double
    public var advances: [UInt32: Double]
    public var defaultAdvance: Double

    public init(size: Double, advances: [UInt32: Double], defaultAdvance: Double) {
        self.size = size
        self.advances = advances
        self.defaultAdvance = defaultAdvance
    }

    public func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        let a = advances[scalar.value] ?? defaultAdvance
        return a * (size / self.size)
    }

    public func glyphIndex(of scalar: Unicode.Scalar) -> Int { 0 }
}

public final class FontMeasurer: TextMeasuring, @unchecked Sendable {
    public let path: String
    private let font: OpaquePointer

    public init?(path: String) {
        guard let f = cf_font_open(path) else { return nil }
        self.path = path
        self.font = f
    }

    deinit { cf_font_close(font) }

    public func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        cf_font_advance_pt(font, scalar.value, size)
    }

    public func glyphIndex(of scalar: Unicode.Scalar) -> Int {
        Int(cf_font_glyph_index(font, scalar.value))
    }

    public func unitsPerEm() -> Int { Int(cf_font_units_per_em(font)) }
    public func glyphCount() -> Int { Int(cf_font_glyph_count(font)) }

    public func shape(_ text: String, features: String) -> [(gid: UInt32, advance: Int32)] {
        let cap = max(text.unicodeScalars.count * 4, 8)
        var glyphs = [UInt32](repeating: 0, count: cap)
        var adv = [Int32](repeating: 0, count: cap)
        var off = [Int32](repeating: 0, count: cap)
        let n = text.withCString { utf8 in
            features.withCString { feat in
                cf_font_shape(font, utf8, feat, &glyphs, &adv, &off, Int32(cap))
            }
        }
        guard n >= 0 else { return [] }
        return (0..<Int(n)).map { (glyphs[$0], adv[$0]) }
    }
}

public enum FontLocator {
    public static func serifJP() -> String? {
        let candidates = [
            "fonts/NotoSerifJP-Regular.otf",
            FileManager.default.currentDirectoryPath + "/fonts/NotoSerifJP-Regular.otf",
            "/home/atsuki/Projects/bunchou/fonts/NotoSerifJP-Regular.otf",
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0) }
    }
}
