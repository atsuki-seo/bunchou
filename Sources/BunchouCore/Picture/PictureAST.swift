import Foundation

public struct PicturePicture: Sendable {
    public var unit: LengthUnit
    public var body: [PictureElement]

    public init(unit: LengthUnit = .centimeter, body: [PictureElement]) {
        self.unit = unit
        self.body = body
    }
}

public enum LengthUnit: String, Sendable, Codable {
    case centimeter
    case millimeter
    case inch
    case point

    public func toCentimeters(_ value: Double) -> Double {
        switch self {
        case .centimeter: return value
        case .millimeter: return value / 10
        case .inch: return value * 2.54
        case .point: return value * 2.54 / 72
        }
    }
}

public struct PointCM: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public enum Coordinate: Sendable, Equatable {
    case cartesian(x: Double, y: Double, unit: LengthUnit)
    case polar(angleDegrees: Double, radius: Double, radiusUnit: LengthUnit)
    indirect case calcBlend(from: Coordinate, to: Coordinate, fraction: Double)
    indirect case calcProjection(point: Coordinate, lineA: Coordinate, lineB: Coordinate)
    indirect case calcAlongPath(fraction: Double, pathSource: String)
}

public enum NodeTextAlign: String, Sendable, Equatable {
    case left
    case center
    case right
}

public enum NodeShapeKind: String, Sendable, Equatable {
    case rectangle
    case circle
    case ellipse
}

public enum PathSegment: Sendable, Equatable {
    case move(Coordinate)
    case line(Coordinate)
    case relativeLine(Coordinate)
    case relativeLinePlus(Coordinate)
    case horizontal(Double, unit: LengthUnit)
    case vertical(Double, unit: LengthUnit)
    case orthoCorner(Coordinate, OrthoCornerKind)
    case rectangle(Coordinate)
    case cubicBezier(control1: Coordinate, control2: Coordinate, end: Coordinate)
    case quadraticBezier(control: Coordinate, end: Coordinate)
    case circle(radius: Double, unit: LengthUnit)
    case arc(startDegrees: Double, endDegrees: Double, radius: Double, radiusUnit: LengthUnit, yRadius: Double?)
    case grid(Coordinate)
    case plot(PlotSpec)
    case close
    case attachedNode(AttachedNodeSpec)
}

public struct AttachedNodeSpec: Sendable, Equatable {
    public var pos: Double
    public var text: String
    public var innerSepCm: Double
    public var outerSepCm: Double
    public var minimumSizeCm: Double?
    public var textAlign: NodeTextAlign
    public var anchor: NodeAnchor

    public init(
        pos: Double = 0.5,
        text: String,
        innerSepCm: Double = 0,
        outerSepCm: Double = 0,
        minimumSizeCm: Double? = nil,
        textAlign: NodeTextAlign = .center,
        anchor: NodeAnchor = .center
    ) {
        self.pos = pos
        self.text = text
        self.innerSepCm = innerSepCm
        self.outerSepCm = outerSepCm
        self.minimumSizeCm = minimumSizeCm
        self.textAlign = textAlign
        self.anchor = anchor
    }
}

public struct NodeSpec: Sendable, Equatable {
    public var id: String?
    public var at: Coordinate
    public var text: String
    public var innerSepCm: Double
    public var outerSepCm: Double
    public var minimumSizeCm: Double?
    public var textAlign: NodeTextAlign
    public var draw: Bool
    public var shape: NodeShapeKind
    public var anchor: NodeAnchor

    public init(
        id: String? = nil,
        at: Coordinate,
        text: String,
        innerSepCm: Double = 0,
        outerSepCm: Double = 0,
        minimumSizeCm: Double? = nil,
        textAlign: NodeTextAlign = .center,
        draw: Bool = false,
        shape: NodeShapeKind = .rectangle,
        anchor: NodeAnchor = .center
    ) {
        self.id = id
        self.at = at
        self.text = text
        self.innerSepCm = innerSepCm
        self.outerSepCm = outerSepCm
        self.minimumSizeCm = minimumSizeCm
        self.textAlign = textAlign
        self.draw = draw
        self.shape = shape
        self.anchor = anchor
    }
}

public enum OrthoCornerKind: Sendable, Equatable {
    case horizontalFirst
    case verticalFirst
}

public enum PathAction: Sendable, Equatable {
    case draw
    case fill
    case fillDraw
    case clip
    case shade
    case pattern
}

public enum ArrowTipKind: String, Sendable, Equatable {
    case `default`
    case stealth
    case latex
    case triangle
    case hooks
    case hook
    case to
    case barrett
    case bracket
}

public struct PathSpec: Sendable, Equatable {
    public var action: PathAction
    public var segments: [PathSegment]
    public var arrowStart: ArrowTipKind?
    public var arrowEnd: ArrowTipKind?
    public var dashed: Bool
    public var shortenCm: Double?
    public init(
        action: PathAction = .draw,
        segments: [PathSegment],
        arrowStart: ArrowTipKind? = nil,
        arrowEnd: ArrowTipKind? = nil,
        dashed: Bool = false,
        shortenCm: Double? = nil
    ) {
        self.action = action
        self.segments = segments
        self.arrowStart = arrowStart
        self.arrowEnd = arrowEnd
        self.dashed = dashed
        self.shortenCm = shortenCm
    }
}

public struct ScopeSpec: Sendable {
    public var transforms: [PictureTransform]
    public var children: [PictureElement]
    public init(transforms: [PictureTransform] = [], children: [PictureElement]) {
        self.transforms = transforms
        self.children = children
    }
}

public enum PictureTransform: Sendable, Equatable {
    case shift(x: Double, xUnit: LengthUnit, y: Double, yUnit: LengthUnit)
    case xShift(Double, LengthUnit)
    case yShift(Double, LengthUnit)
    case rotate(degrees: Double)
    case scale(x: Double, y: Double)
}

public struct ForeachSpec: Sendable {
    public var variables: [String]
    public var rows: [[String]]
    public var bodySource: String
    public init(variables: [String], rows: [[String]], bodySource: String) {
        self.variables = variables
        self.rows = rows
        self.bodySource = bodySource
    }
}

public struct MatrixOfNodesSpec: Sendable {
    public var rows: [[String]]
    public var columnSepCm: Double?
    public var rowSepCm: Double?

    public init(rows: [[String]], columnSepCm: Double? = nil, rowSepCm: Double? = nil) {
        self.rows = rows
        self.columnSepCm = columnSepCm
        self.rowSepCm = rowSepCm
    }
}

public enum PictureElement: Sendable {
    case scope(ScopeSpec)
    case path(PathSpec)
    case node(NodeSpec)
    case matrix(MatrixOfNodesSpec)
    case foreach(ForeachSpec)
}