import CFont
import Foundation

public struct FontFace: Sendable, Equatable {
    public var path: String
    public var faceIndex: Int
    public var family: String
    public var style: String
    public var sha256: String

    public init(path: String, faceIndex: Int, family: String, style: String, sha256: String) {
        self.path = path
        self.faceIndex = faceIndex
        self.family = family
        self.style = style
        self.sha256 = sha256
    }
}

public struct FontSet: Sendable {
    public var faces: [FontRole: FontFace]

    public init(faces: [FontRole: FontFace]) {
        self.faces = faces
    }

    public func face(_ role: FontRole) -> FontFace? { faces[role] }

    public func path(_ role: FontRole) -> String? { face(role)?.path }
}

public struct FontLocateError: Error, Sendable, Equatable {
    public var role: FontRole
    public var message: String
}

public enum FontLocator {
    private static let cacheLock = NSLock()
    private nonisolated(unsafe) static var cachedDefault: FontSet?
    private nonisolated(unsafe) static var cachedOverrideKey: String?
    private nonisolated(unsafe) static var cachedOverride: FontSet?

    public static func serifJP() -> String? {
        defaultSet()?.path(.jpSerif)
    }

    public static func defaultSet(jpSerifOverride: String? = nil) -> FontSet? {
        switch resolve(jpSerifOverride: jpSerifOverride) {
        case .success(let set): return set
        case .failure: return nil
        }
    }

    public static func resolve(jpSerifOverride: String? = nil) -> Result<FontSet, FontLocateError> {
        cacheLock.lock()
        if let override = jpSerifOverride {
            if cachedOverrideKey == override, let cachedOverride {
                cacheLock.unlock()
                return .success(cachedOverride)
            }
        } else if let cachedDefault {
            cacheLock.unlock()
            return .success(cachedDefault)
        }
        cacheLock.unlock()
        var faces: [FontRole: FontFace] = [:]
        for role in FontRole.allCases {
            let pin = pins[role]!
            switch resolveRole(role, pin: pin, jpSerifOverride: role == .jpSerif ? jpSerifOverride : nil) {
            case .success(let face):
                faces[role] = face
            case .failure(let err):
                return .failure(err)
            }
        }
        let set = FontSet(faces: faces)
        cacheLock.lock()
        if let override = jpSerifOverride {
            cachedOverrideKey = override
            cachedOverride = set
        } else {
            cachedDefault = set
        }
        cacheLock.unlock()
        return .success(set)
    }

    private static let pins: [FontRole: FontPin] = [
        .jpSerif: FontPin(
            family: "Noto Serif JP",
            styleContains: "Regular",
            fileName: "NotoSerifJP-Regular.otf",
            sha256: "2c9a12dbd4f2408c4610c7ee84a108b62d7236c3775baed618c64d9cb44b2f04",
            requiresMath: false
        ),
        .jpSans: FontPin(
            family: "Noto Sans JP",
            styleContains: "Regular",
            fileName: "NotoSansJP-Regular.otf",
            sha256: "dff723ba59d57d136764a04b9b2d03205544f7cd785a711442d6d2d085ac5073",
            requiresMath: false
        ),
        .latinRoman: FontPin(
            family: "Latin Modern Roman",
            styleContains: "Regular",
            fileName: "lmroman10-regular.otf",
            sha256: "1aa18cfefa58132c52ce5de70db1fd1154201c19cd2b2cdaffba4906a33e6852",
            requiresMath: false,
            texPaths: ["/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-regular.otf"]
        ),
        .latinItalic: FontPin(
            family: "Latin Modern Roman",
            styleContains: "Italic",
            fileName: "lmroman10-italic.otf",
            sha256: "c1fce25075567bb8dbf2151658c3b442690041db17a2d49fc9e55905ea5b7169",
            requiresMath: false,
            texPaths: ["/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-italic.otf"]
        ),
        .latinBold: FontPin(
            family: "Latin Modern Roman",
            styleContains: "Bold",
            fileName: "lmroman10-bold.otf",
            sha256: "102fe06c430a8b681b2bf6876b7cd967ae4d47b4b6b41d915eb7913b726d9fb1",
            requiresMath: false,
            texPaths: ["/usr/share/texmf-dist/fonts/opentype/public/lm/lmroman10-bold.otf"]
        ),
        .math: FontPin(
            family: "Latin Modern Math",
            styleContains: "Regular",
            fileName: "latinmodern-math.otf",
            sha256: "6075562b771f8b82f0c179e363389684f2dd09de30038269e2628e504bd7be0f",
            requiresMath: true,
            texPaths: ["/usr/share/texmf-dist/fonts/opentype/public/lm-math/latinmodern-math.otf"]
        ),
        .mono: FontPin(
            family: "Latin Modern Mono",
            styleContains: "Regular",
            fileName: "lmmono10-regular.otf",
            sha256: "22deb6d3be3ffcb40b33f0e010afb256c677d97c2a2bdee1f5740cdc97751558",
            requiresMath: false,
            texPaths: ["/usr/share/texmf-dist/fonts/opentype/public/lm/lmmono10-regular.otf"]
        ),
    ]

    private struct FontPin {
        var family: String
        var styleContains: String
        var fileName: String
        var sha256: String?
        var requiresMath: Bool
        var texPaths: [String] = []
    }

    private static func resolveRole(
        _ role: FontRole,
        pin: FontPin,
        jpSerifOverride: String?
    ) -> Result<FontFace, FontLocateError> {
        if let override = jpSerifOverride {
            if let face = matchPin(at: override, pin: pin) {
                return .success(face)
            }
            return .failure(FontLocateError(
                role: role,
                message: "pin mismatch for \(override)"
            ))
        }
        var candidates: [String] = []
        if let bundled = ResourceLocator.resolve("fonts/\(pin.fileName)") {
            candidates.append(bundled)
        }
        if let user = userFontPath(pin.fileName) {
            candidates.append(user)
        }
        for tex in pin.texPaths where FileManager.default.fileExists(atPath: tex) {
            candidates.append(tex)
        }
        var seen = Set<String>()
        for path in candidates {
            guard seen.insert(path).inserted else { continue }
            if let face = matchPin(at: path, pin: pin) {
                return .success(face)
            }
        }
        return .failure(FontLocateError(role: role, message: "no matching font for \(pin.fileName)"))
    }

    private static func userFontPath(_ fileName: String) -> String? {
        let rel = "bunchou/fonts/\(fileName)"
        if let xdg = ProcessInfo.processInfo.environment["XDG_DATA_HOME"], !xdg.isEmpty {
            let path = (xdg as NSString).appendingPathComponent(rel)
            if FileManager.default.fileExists(atPath: path) { return path }
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let path = home.appendingPathComponent(".local/share/\(rel)").path
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    private static func matchPin(at path: String, pin: FontPin) -> FontFace? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let count = Int(cf_font_face_count(path))
        guard count > 0 else { return nil }
        guard let fileHash = sha256Hex(ofFile: path) else { return nil }
        if let expected = pin.sha256, fileHash != expected { return nil }
        for idx in 0..<count {
            guard let font = cf_font_open_face(path, Int32(idx)) else { continue }
            defer { cf_font_close(font) }
            let family = String(cString: cf_font_family_name(font))
            let style = String(cString: cf_font_style_name(font))
            guard family == pin.family else { continue }
            guard style.localizedCaseInsensitiveContains(pin.styleContains) else { continue }
            if pin.requiresMath, cf_font_has_math(font) == 0 { continue }
            return FontFace(
                path: absolutePath(path),
                faceIndex: idx,
                family: family,
                style: style,
                sha256: fileHash
            )
        }
        return nil
    }

    private static func sha256Hex(ofFile path: String) -> String? {
        var out = [CChar](repeating: 0, count: 65)
        let rc = path.withCString { cf_sha256_file($0, &out) }
        guard rc == 0 else { return nil }
        return String(cString: out)
    }

    private static func absolutePath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }
}

public final class FontSetMeasurer: TextMeasuring, @unchecked Sendable {
    public let fonts: [FontRole: FontMeasurer]
    public let fallback: FontMeasurer

    public init?(set: FontSet) {
        guard set.faces.count == FontRole.allCases.count else { return nil }
        var fonts: [FontRole: FontMeasurer] = [:]
        for role in FontRole.allCases {
            guard let face = set.face(role),
                  let m = FontMeasurer(path: face.path, faceIndex: face.faceIndex)
            else { return nil }
            fonts[role] = m
        }
        guard let jp = fonts[.jpSerif] else { return nil }
        self.fonts = fonts
        self.fallback = jp
    }

    public func measurer(_ role: FontRole) -> FontMeasurer {
        guard let m = fonts[role] else {
            preconditionFailure("missing measurer for \(role)")
        }
        return m
    }

    public func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        Classes.usesJapaneseFont(scalar)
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
        Classes.usesJapaneseFont(scalar) ? .jpSerif : .latinRoman
    }
}