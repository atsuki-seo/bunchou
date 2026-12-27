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
        Affine2D(a: a, b: b, c: c, d: d, tx: tx + a * dx + c * dy, ty: ty + b * dx + d * dy)
    }

    public func concat(_ inner: Affine2D) -> Affine2D {
        Affine2D(
            a: a * inner.a + c * inner.b,
            b: b * inner.a + d * inner.b,
            c: a * inner.c + c * inner.d,
            d: b * inner.c + d * inner.d,
            tx: a * inner.tx + c * inner.ty + tx,
            ty: b * inner.tx + d * inner.ty + ty
        )
    }

    public static func shift(dx: Double, dy: Double) -> Affine2D {
        Affine2D(a: 1, b: 0, c: 0, d: 1, tx: dx, ty: dy)
    }

    public static func rotate(degrees: Double) -> Affine2D {
        let rad = degrees * .pi / 180
        let c = cos(rad)
        let s = sin(rad)
        return Affine2D(a: c, b: s, c: -s, d: c, tx: 0, ty: 0)
    }

    public static func scale(sx: Double, sy: Double) -> Affine2D {
        Affine2D(a: sx, b: 0, c: 0, d: sy, tx: 0, ty: 0)
    }
}

public enum ShadePaintKind: Sendable, Equatable {
    case axialVertical(top: RGBColor, bottom: RGBColor)
    case axialHorizontal(left: RGBColor, right: RGBColor)
    case radial(inner: RGBColor, outer: RGBColor)
}

public enum DrawingCommand: Sendable, Equatable {
    case pushTransform(Affine2D)
    case popTransform
    case pushClip([PointCM])
    case popClip
    case strokePolyline([PointCM], lineWidth: Double, dashed: Bool)
    case arrowHead(at: PointCM, direction: PointCM, kind: ArrowTipKind, lineWidth: Double)
    case fillPath([PointCM], fillRule: FillRule)
    case shadePath([PointCM], shade: ShadePaintKind)
    case fadeFill([PointCM], color: RGBColor, fading: BuiltinFading)
    case patternFill([PointCM], pattern: BuiltinPattern, color: RGBColor?)
    case textNode(at: PointCM, text: String, widthCm: Double, heightCm: Double, align: NodeTextAlign)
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