import Foundation

enum PictureArrow {
    struct Shaft {
        var sx: Double
        var sy: Double
        var ex: Double
        var ey: Double
        var ux: Double
        var uy: Double
    }

    static func shorten(x1: Double, y1: Double, x2: Double, y2: Double, padCm: Double) -> Shaft {
        let dx = x2 - x1
        let dy = y2 - y1
        let len = max(hypot(dx, dy), 1e-6)
        let ux = dx / len
        let uy = dy / len
        return Shaft(
            sx: x1 + ux * padCm,
            sy: y1 + uy * padCm,
            ex: x2 - ux * padCm,
            ey: y2 - uy * padCm,
            ux: ux,
            uy: uy
        )
    }

    static func headPoints(tip: PointCM, shaft: Shaft, kind: ArrowTipKind, sizeCm: Double) -> [PointCM] {
        let ah = sizeCm * kind.lengthFactor
        let wing = ah * kind.wingFactor
        let tipPt = tip
        let baseL = PointCM(
            x: tipPt.x - shaft.ux * ah - shaft.uy * wing,
            y: tipPt.y - shaft.uy * ah + shaft.ux * wing
        )
        let baseR = PointCM(
            x: tipPt.x - shaft.ux * ah + shaft.uy * wing,
            y: tipPt.y - shaft.uy * ah - shaft.ux * wing
        )
        switch kind {
        case .latex:
            let notch = PointCM(
                x: tipPt.x - shaft.ux * ah * 0.72,
                y: tipPt.y - shaft.uy * ah * 0.72
            )
            return [baseL, tipPt, notch, baseR, tipPt]
        default:
            return [baseL, tipPt, baseR]
        }
    }

    static func tipPadCm(_ kind: ArrowTipKind) -> Double {
        0.28 * kind.lengthFactor
    }
}

private extension ArrowTipKind {
    var lengthFactor: Double {
        switch self {
        case .default, .stealth: return 1
        case .latex: return 1.15
        case .triangle: return 0.85
        }
    }

    var wingFactor: Double {
        switch self {
        case .triangle: return 0.65
        case .stealth: return 0.45
        default: return 0.5
        }
    }
}