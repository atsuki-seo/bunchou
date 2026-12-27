import Foundation

public enum BuiltinFading: String, Sendable, Equatable {
    case fadeOut = "fade out"
    case fadeIn = "fade in"
    case fadeUp = "fade up"
    case fadeDown = "fade down"
    case fadeLeft = "fade left"
    case fadeRight = "fade right"
    case north
    case south
    case east
    case west
}

public enum PictureFadingCatalog {
    public static let resolveNamesByLength: [(String, BuiltinFading)] = [
        ("fade out", .fadeOut),
        ("fade in", .fadeIn),
        ("fade up", .fadeUp),
        ("fade down", .fadeDown),
        ("fade left", .fadeLeft),
        ("fade right", .fadeRight),
        ("north", .north),
        ("south", .south),
        ("east", .east),
        ("west", .west),
    ].sorted { $0.0.count > $1.0.count }

    public static func resolve(_ raw: String) -> BuiltinFading? {
        let normalized = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if let fading = BuiltinFading(rawValue: normalized) { return fading }
        for (name, fading) in resolveNamesByLength where name == normalized {
            return fading
        }
        return nil
    }

  public static func maskShade(for fading: BuiltinFading) -> ShadePaintKind {
        let white = RGBColor(r: 1, g: 1, b: 1)
        let black = RGBColor(r: 0, g: 0, b: 0)
        switch fading {
        case .south, .fadeDown:
            return .axialVertical(top: white, bottom: black)
        case .north, .fadeUp:
            return .axialVertical(top: black, bottom: white)
        case .west, .fadeLeft:
            return .axialHorizontal(left: black, right: white)
        case .east, .fadeRight:
            return .axialHorizontal(left: white, right: black)
        case .fadeOut:
            return .radial(inner: white, outer: black)
        case .fadeIn:
            return .radial(inner: black, outer: white)
        }
    }
}