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
}

public enum PathSegment: Sendable, Equatable {
    case move(Coordinate)
    case line(Coordinate)
    case relativeLine(Coordinate)
    case horizontal(Double, unit: LengthUnit)
    case vertical(Double, unit: LengthUnit)
    case orthoCorner(Coordinate, OrthoCornerKind)
    case rectangle(Coordinate)
    case close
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
}

public struct PathSpec: Sendable, Equatable {
    public var action: PathAction
    public var segments: [PathSegment]
    public var arrowStart: ArrowTipKind?
    public var arrowEnd: ArrowTipKind?
    public var dashed: Bool
    public init(
        action: PathAction = .draw,
        segments: [PathSegment],
        arrowStart: ArrowTipKind? = nil,
        arrowEnd: ArrowTipKind? = nil,
        dashed: Bool = false
    ) {
        self.action = action
        self.segments = segments
        self.arrowStart = arrowStart
        self.arrowEnd = arrowEnd
        self.dashed = dashed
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
    public var variable: String
    public var values: [String]
    public var bodySource: String
    public init(variable: String, values: [String], bodySource: String) {
        self.variable = variable
        self.values = values
        self.bodySource = bodySource
    }
}

public struct MatrixOfNodesSpec: Sendable {
    public var rows: [[String]]
    public init(rows: [[String]]) { self.rows = rows }
}

public enum PictureElement: Sendable {
    case scope(ScopeSpec)
    case path(PathSpec)
    case node(id: String?, at: Coordinate, text: String)
    case matrix(MatrixOfNodesSpec)
    case foreach(ForeachSpec)
}