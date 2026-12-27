import Foundation

public struct DrawingBBox: Sendable, Equatable {
    public var minX: Double
    public var minY: Double
    public var maxX: Double
    public var maxY: Double

    public static let empty = DrawingBBox(minX: .infinity, minY: .infinity, maxX: -.infinity, maxY: -.infinity)

    public mutating func include(x: Double, y: Double) {
        minX = min(minX, x)
        minY = min(minY, y)
        maxX = max(maxX, x)
        maxY = max(maxY, y)
    }

    public mutating func union(_ other: DrawingBBox) {
        if other.minX.isInfinite { return }
        include(x: other.minX, y: other.minY)
        include(x: other.maxX, y: other.maxY)
    }

    public var width: Double { maxX - minX }
    public var height: Double { maxY - minY }
}

public struct Affine2D: Sendable, Equatable {
    public var a: Double
    public var b: Double
    public var c: Double
    public var d: Double
    public var tx: Double
    public var ty: Double

    public static let identity = Affine2D(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)

    public func apply(_ p: PointCM) -> PointCM {
        PointCM(
            x: a * p.x + c * p.y + tx,
            y: b * p.x + d * p.y + ty
        )
    }

    public func translated(dx: Double, dy: Double) -> Affine2D {
        Affine2D(a: a, b: b, c: c, d: d, tx: tx + dx, ty: ty + dy)
    }
}

public enum DrawingCommand: Sendable, Equatable {
    case pushTransform(Affine2D)
    case popTransform
    case pushClip
    case popClip
    case strokePolyline([PointCM], lineWidth: Double, dashed: Bool)
    case fillPath([PointCM], fillRule: FillRule)
}

public enum FillRule: Sendable, Equatable {
    case nonzero
    case evenOdd
}

public struct DrawingProgram: Sendable {
    public var commands: [DrawingCommand]
    public var bbox: DrawingBBox

    public init(commands: [DrawingCommand], bbox: DrawingBBox) {
        self.commands = commands
        self.bbox = bbox
    }
}