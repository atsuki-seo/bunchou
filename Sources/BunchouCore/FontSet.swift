import Foundation

public struct FontSet: Sendable {
    public var paths: [FontRole: String]

    public init(paths: [FontRole: String]) {
        self.paths = paths
    }

    public func path(_ role: FontRole) -> String? { paths[role] }
}

public enum FontLocator {
    public static func serifJP() -> String? {
        firstExisting([
            "fonts/NotoSerifJP-Regular.otf",
            FileManager.default.currentDirectoryPath + "/fonts/NotoSerifJP-Regular.otf",
            "/home/atsuki/Projects/bunchou/fonts/NotoSerifJP-Regular.otf",
        ])
    }

    public static func defaultSet(japanese: String? = nil) -> FontSet? {
        guard let jp = japanese ?? serifJP() else { return nil }
        var paths: [FontRole: String] = [.jpSerif: jp]
        let pairs: [(FontRole, [String])] = [
            (.jpSans, [
                "fonts/NotoSansJP-Regular.otf",
                FileManager.default.currentDirectoryPath + "/fonts/NotoSansJP-Regular.otf",
                "/home/atsuki/Projects/bunchou/fonts/NotoSansJP-Regular.otf",
            ]),
            (.latinRoman, [
                "/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-regular.otf",
                "/usr/share/fonts/liberation/LiberationSerif-Regular.ttf",
            ]),
            (.latinItalic, [
                "/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-italic.otf",
                "/usr/share/fonts/liberation/LiberationSerif-Italic.ttf",
            ]),
            (.latinBold, [
                "/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-bold.otf",
                "/usr/share/fonts/liberation/LiberationSerif-Bold.ttf",
            ]),
            (.math, [
                "/usr/share/texmf-dist/fonts/opentype/public/lm-math/latinmodern-math.otf",
            ]),
            (.mono, [
                "/usr/share/texmf-dist/fonts/opentype/public/lm/lmmono10-regular.otf",
                "/usr/share/fonts/liberation/LiberationMono-Regular.ttf",
            ]),
        ]
        for (role, cands) in pairs {
            if let p = firstExisting(cands) { paths[role] = p }
        }
        return FontSet(paths: paths)
    }

    static func firstExisting(_ candidates: [String]) -> String? {
        candidates.first { FileManager.default.fileExists(atPath: $0) }
    }
}

public final class FontSetMeasurer: TextMeasuring, @unchecked Sendable {
    public let fonts: [FontRole: FontMeasurer]
    public let fallback: FontMeasurer

    public init?(set: FontSet) {
        var fonts: [FontRole: FontMeasurer] = [:]
        for (role, path) in set.paths {
            guard let m = FontMeasurer(path: path) else { continue }
            fonts[role] = m
        }
        guard let fb = fonts[.jpSerif] ?? fonts.values.first else { return nil }
        self.fonts = fonts
        self.fallback = fb
    }

    public func measurer(_ role: FontRole) -> FontMeasurer {
        fonts[role] ?? fallback
    }

    public func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        role(for: scalar) == .jpSerif || Classes.isWaji(Classes.classify(scalar))
            ? fallback.advance(of: scalar, size: size)
            : measurer(.latinRoman).advance(of: scalar, size: size)
    }

    public func glyphIndex(of scalar: Unicode.Scalar) -> Int {
        fallback.glyphIndex(of: scalar)
    }

    public func advance(of scalar: Unicode.Scalar, size: Double, role: FontRole) -> Double {
        measurer(role).advance(of: scalar, size: size)
    }

    public func role(for scalar: Unicode.Scalar) -> FontRole {
        Classes.isWaji(Classes.classify(scalar)) ? .jpSerif : .latinRoman
    }
}
