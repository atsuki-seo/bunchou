import Foundation

public enum NodeRelativeDirection: String, Sendable, Equatable {
    case above
    case below
    case left
    case right
    case aboveLeft = "above left"
    case aboveRight = "above right"
    case belowLeft = "below left"
    case belowRight = "below right"

    static func fromBracketKey(_ key: String) -> NodeRelativeDirection? {
        let normalized = key.trimmingCharacters(in: .whitespaces).lowercased()
        if let exact = NodeRelativeDirection(rawValue: normalized) { return exact }
        switch normalized {
        case "above left", "above_left": return .aboveLeft
        case "above right", "above_right": return .aboveRight
        case "below left", "below_left": return .belowLeft
        case "below right", "below_right": return .belowRight
        default: return nil
        }
    }

    var selfAnchor: NodeAnchor {
        switch self {
        case .above, .aboveLeft, .aboveRight: return .south
        case .below, .belowLeft, .belowRight: return .north
        case .left: return .east
        case .right: return .west
        }
    }

    var refAnchor: NodeAnchor {
        switch self {
        case .above, .aboveLeft, .aboveRight: return .north
        case .below, .belowLeft, .belowRight: return .south
        case .left: return .west
        case .right: return .east
        }
    }

    func offset(distanceCm: Double) -> PointCM {
        let d = distanceCm
        switch self {
        case .above: return PointCM(x: 0, y: d)
        case .below: return PointCM(x: 0, y: -d)
        case .left: return PointCM(x: -d, y: 0)
        case .right: return PointCM(x: d, y: 0)
        case .aboveLeft: return PointCM(x: -d / sqrt(2), y: d / sqrt(2))
        case .aboveRight: return PointCM(x: d / sqrt(2), y: d / sqrt(2))
        case .belowLeft: return PointCM(x: -d / sqrt(2), y: -d / sqrt(2))
        case .belowRight: return PointCM(x: d / sqrt(2), y: -d / sqrt(2))
        }
    }
}

public struct NodeRelativePlacement: Sendable, Equatable {
    public var direction: NodeRelativeDirection
    public var ofNode: String
    public var distanceCm: Double

    public init(direction: NodeRelativeDirection, ofNode: String, distanceCm: Double = 1.0) {
        self.direction = direction
        self.ofNode = ofNode
        self.distanceCm = distanceCm
    }
}

enum PictureNodePositioning {
    static let defaultNodeDistanceCm = 1.0

    static func compassPoint(in box: DrawingBBox, anchor: NodeAnchor) -> PointCM {
        let cx = (box.minX + box.maxX) / 2
        let cy = (box.minY + box.maxY) / 2
        switch anchor {
        case .center: return PointCM(x: cx, y: cy)
        case .north: return PointCM(x: cx, y: box.maxY)
        case .south: return PointCM(x: cx, y: box.minY)
        case .east: return PointCM(x: box.maxX, y: cy)
        case .west: return PointCM(x: box.minX, y: cy)
        case .northEast: return PointCM(x: box.maxX, y: box.maxY)
        case .northWest: return PointCM(x: box.minX, y: box.maxY)
        case .southEast: return PointCM(x: box.maxX, y: box.minY)
        case .southWest: return PointCM(x: box.minX, y: box.minY)
        }
    }

    static func placement(
        for spec: NodeSpec,
        relative: NodeRelativePlacement,
        context: PictureBuildContext
    ) -> PointCM? {
        guard let refBox = context.nodeBoxes[relative.ofNode], !refBox.minX.isInfinite else { return nil }
        let metrics = PictureNodeMetrics.box(for: spec)
        let refW = refBox.maxX - refBox.minX
        let refH = refBox.maxY - refBox.minY
        let selfW = metrics.width
        let selfH = metrics.height
        let refCenter = compassPoint(in: refBox, anchor: .center)
        let d = relative.distanceCm
        let center: PointCM
        switch relative.direction {
        case .above:
            center = PointCM(x: refCenter.x, y: refCenter.y + refH / 2 + d + selfH / 2)
        case .below:
            center = PointCM(x: refCenter.x, y: refCenter.y - refH / 2 - d - selfH / 2)
        case .left:
            center = PointCM(x: refCenter.x - refW / 2 - d - selfW / 2, y: refCenter.y)
        case .right:
            center = PointCM(x: refCenter.x + refW / 2 + d + selfW / 2, y: refCenter.y)
        case .aboveLeft:
            let step = (refH + selfH) / 2 + d
            center = PointCM(x: refCenter.x - step, y: refCenter.y + step)
        case .aboveRight:
            let step = (refH + selfH) / 2 + d
            center = PointCM(x: refCenter.x + step, y: refCenter.y + step)
        case .belowLeft:
            let step = (refH + selfH) / 2 + d
            center = PointCM(x: refCenter.x - step, y: refCenter.y - step)
        case .belowRight:
            let step = (refH + selfH) / 2 + d
            center = PointCM(x: refCenter.x + step, y: refCenter.y - step)
        }
        return NodeAnchor.placementPoint(
            center: center,
            anchor: relative.direction.selfAnchor,
            width: selfW,
            height: selfH
        )
    }

    static func resolvePlacement(
        _ spec: NodeSpec,
        context: PictureBuildContext,
        resolveCoordinate: (Coordinate, PictureBuildContext) -> PointCM
    ) -> PointCM {
        if let rel = spec.relativePlacement, let p = placement(for: spec, relative: rel, context: context) {
            return p
        }
        return resolveCoordinate(spec.at, context)
    }
}