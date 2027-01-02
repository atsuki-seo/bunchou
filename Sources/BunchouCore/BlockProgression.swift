import Foundation

public enum BlockProgression: String, Sendable, Equatable {
    case horizontal
    case vertical
}

public enum BlockProgressionResolution {
    public static let defaultProgression: BlockProgression = .horizontal

    public static func mapToken(_ raw: String) throws -> BlockProgression {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch t {
        case "horizontal", "yoko", "yokogaki", "lr-tb":
            return .horizontal
        case "vertical", "tate", "tategaki", "tb-rl":
            return .vertical
        default:
            throw ParseError.message("unknown block-progression: \(raw) (horizontal | vertical)")
        }
    }
}