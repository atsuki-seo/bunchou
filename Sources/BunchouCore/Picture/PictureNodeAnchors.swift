import Foundation

public enum NodeAnchor: String, Sendable, Equatable {
    case center
    case north
    case south
    case east
    case west
    case northEast = "north east"
    case northWest = "north west"
    case southEast = "south east"
    case southWest = "south west"

    public static func fromCompassPhrase(_ raw: String) -> NodeAnchor {
        let normalized = raw
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
        return NodeAnchor(rawValue: normalized) ?? .center
    }

    static func centerFromPlacement(
        _ placement: PointCM,
        anchor: NodeAnchor,
        width: Double,
        height: Double
    ) -> PointCM {
        let hx = width / 2
        let hy = height / 2
        switch anchor {
        case .center:
            return placement
        case .north:
            return PointCM(x: placement.x, y: placement.y - hy)
        case .south:
            return PointCM(x: placement.x, y: placement.y + hy)
        case .east:
            return PointCM(x: placement.x - hx, y: placement.y)
        case .west:
            return PointCM(x: placement.x + hx, y: placement.y)
        case .northEast:
            return PointCM(x: placement.x - hx, y: placement.y - hy)
        case .northWest:
            return PointCM(x: placement.x + hx, y: placement.y - hy)
        case .southEast:
            return PointCM(x: placement.x - hx, y: placement.y + hy)
        case .southWest:
            return PointCM(x: placement.x + hx, y: placement.y + hy)
        }
    }

    static func placementPoint(
        center: PointCM,
        anchor: NodeAnchor,
        width: Double,
        height: Double
    ) -> PointCM {
        let hx = width / 2
        let hy = height / 2
        switch anchor {
        case .center:
            return center
        case .north:
            return PointCM(x: center.x, y: center.y + hy)
        case .south:
            return PointCM(x: center.x, y: center.y - hy)
        case .east:
            return PointCM(x: center.x + hx, y: center.y)
        case .west:
            return PointCM(x: center.x - hx, y: center.y)
        case .northEast:
            return PointCM(x: center.x + hx, y: center.y + hy)
        case .northWest:
            return PointCM(x: center.x - hx, y: center.y + hy)
        case .southEast:
            return PointCM(x: center.x + hx, y: center.y - hy)
        case .southWest:
            return PointCM(x: center.x - hx, y: center.y - hy)
        }
    }
}