import Foundation

/// UAX #50-inspired orientation for vertical lines (engine subset).
public enum VerticalGlyphOrientation: Sendable {
    case upright
    case sidewaysClockwise
}

public enum VerticalTypography {
  public static func orientation(for scalar: Unicode.Scalar, profile: TextLayoutProfile) -> VerticalGlyphOrientation {
        let cls = Classes.classify(scalar, japanese: profile != .western)
        let mode = TextLayoutProfileResolution.layoutMode(for: cls, profile: profile)
        switch mode {
        case .western:
            return .sidewaysClockwise
        case .jlreq, .mixed:
            if cls == .western {
                return .sidewaysClockwise
            }
            return .upright
        }
    }

    public static func rotationDegrees(for orientation: VerticalGlyphOrientation) -> Double {
        switch orientation {
        case .upright: return 0
        case .sidewaysClockwise: return -90
        }
    }

    /// OpenType `vert` feature tag for upright CJK forms where available.
    public static let vertFeature = "vert"

    public static func shapedAdvance(
        _ scalar: Unicode.Scalar,
        size: Double,
        role: FontRole,
        fonts: FontSetMeasurer?,
        upright: Bool
    ) -> Double {
        guard let fonts else { return size * 0.5 }
        if upright {
            let m = fonts.measurer(role)
            let shaped = m.shape(String(scalar), features: vertFeature)
            if let first = shaped.first, first.advance > 0 {
                let upem = Double(m.unitsPerEm())
                return Double(first.advance) / upem * size
            }
        }
        return fonts.advance(of: scalar, size: size, role: role)
    }
}