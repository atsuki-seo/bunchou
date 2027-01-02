public enum TextLayoutProfile: String, Sendable, Equatable {
    case western
    case jlreq
    case mixed
}

public enum TextLayoutProfileResolution {
    /// Default when `language:` is omitted (Japanese publishing platform).
    public static let defaultProfile: TextLayoutProfile = .jlreq

    public static func mapLanguageToken(_ raw: String) throws -> TextLayoutProfile {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch t {
        case "western", "en", "english", "latin":
            return .western
        case "jlreq", "ja", "japanese":
            return .jlreq
        case "mixed", "ja-en", "bilingual":
            return .mixed
        default:
            throw ParseError.message("unknown language: \(raw) (western | jlreq | mixed or en | ja | mixed)")
        }
    }

    public static func effective(languageDeclared: String, languageFlag: Bool) -> TextLayoutProfile {
        guard languageFlag, !languageDeclared.trimmingCharacters(in: .whitespaces).isEmpty else {
            return defaultProfile
        }
        return (try? mapLanguageToken(languageDeclared)) ?? defaultProfile
    }

    public static func layoutMode(for charClass: CharClass, profile: TextLayoutProfile) -> TextLayoutProfile {
        switch profile {
        case .jlreq, .western:
            return profile
        case .mixed:
            if charClass == .western || charClass == .space || charClass == .westernSpace
                || charClass == .groupedNumeral || charClass == .unitSymbol {
                return .western
            }
            return .jlreq
        }
    }
}