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

public struct RGBColor: Sendable, Equatable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }
}

public enum ShadeKind: Sendable, Equatable {
    case axialVertical(top: RGBColor, bottom: RGBColor)
    case axialHorizontal(left: RGBColor, right: RGBColor)
    case radial(inner: RGBColor, outer: RGBColor)
    case catalog(String)
}

public struct ShadeSpec: Sendable, Equatable {
    public var kind: ShadeKind

    public init(kind: ShadeKind) {
        self.kind = kind
    }
}

public struct PatternSpec: Sendable, Equatable {
    public var patternName: String
    public var options: [String: String]
    public var color: RGBColor?

    public init(patternName: String, options: [String: String] = [:], color: RGBColor? = nil) {
        self.patternName = patternName
        self.options = options
        self.color = color
    }

    public func resolveTile(
        declared: [String: DeclaredPatternDefinition] = [:],
        defaultLineWidthCm: Double = PatternTileCatalog.defaultMetaLineWidthCm
    ) -> PatternTile {
        PatternTileCatalog.resolve(
            name: patternName,
            options: options,
            declared: declared,
            defaultLineWidthCm: defaultLineWidthCm
        )
    }
}

public struct DeclarePatternSpec: Sendable, Equatable {
    public var name: String
    public var definition: DeclaredPatternDefinition

    public init(name: String, definition: DeclaredPatternDefinition = DeclaredPatternDefinition(catalogName: "Lines")) {
        self.name = name
        self.definition = definition
    }
}

public struct FitNodeSpec: Sendable, Equatable {
    public var id: String?
    public var fitIDs: [String]
    public var innerSepCm: Double
    public var draw: Bool
    public var fill: Bool

    public init(
        id: String? = nil,
        fitIDs: [String],
        innerSepCm: Double = 0,
        draw: Bool = false,
        fill: Bool = false
    ) {
        self.id = id
        self.fitIDs = fitIDs
        self.innerSepCm = innerSepCm
        self.draw = draw
        self.fill = fill
    }
}

public enum Coordinate: Sendable, Equatable {
    case cartesian(x: Double, y: Double, unit: LengthUnit)
    case polar(angleDegrees: Double, radius: Double, radiusUnit: LengthUnit)
    case named(String)
    case barycentric(weights: [String: Double])
    case canvas(x: Double, y: Double, xUnit: LengthUnit, yUnit: LengthUnit)
    case threeD(x: Double, y: Double, z: Double, unit: LengthUnit)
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
    case diamond
    case star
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
    case parabola(end: Coordinate)
    case parabolaBend(bend: Coordinate, end: Coordinate)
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
    /// Offset along the path left normal (TikZ `above=<dim>` on a path node).
    public var perpOffsetCm: Double
    public var sloped: Bool

    public init(
        pos: Double = 0.5,
        text: String,
        innerSepCm: Double = 0,
        outerSepCm: Double = 0,
        minimumSizeCm: Double? = nil,
        textAlign: NodeTextAlign = .center,
        anchor: NodeAnchor = .center,
        perpOffsetCm: Double = 0,
        sloped: Bool = false
    ) {
        self.pos = pos
        self.text = text
        self.innerSepCm = innerSepCm
        self.outerSepCm = outerSepCm
        self.minimumSizeCm = minimumSizeCm
        self.textAlign = textAlign
        self.anchor = anchor
        self.perpOffsetCm = perpOffsetCm
        self.sloped = sloped
    }
}

public enum PathDecorationKind: Sendable, Equatable {
    case snake(amplitudeCm: Double, segmentLengthCm: Double)
    case zigzag(amplitudeCm: Double, segmentLengthCm: Double)
    case brace(mirror: Bool, raiseCm: Double, amplitudeCm: Double)
}

public struct NodeSpec: Sendable, Equatable {
    public var id: String?
    public var at: Coordinate
    public var text: String
    public var innerSepCm: Double
    public var outerSepCm: Double
    public var minimumSizeCm: Double?
    public var fixedWidthCm: Double?
    public var fixedHeightCm: Double?
    public var textAlign: NodeTextAlign
    public var draw: Bool
    public var fill: Bool
    public var dropShadow: Bool
    public var shape: NodeShapeKind
    public var anchor: NodeAnchor
    public var fitTargets: [String]?
    public var relativePlacement: NodeRelativePlacement?
    public var circleThrough: Coordinate?

    public init(
        id: String? = nil,
        at: Coordinate,
        text: String,
        innerSepCm: Double = 0,
        outerSepCm: Double = 0,
        minimumSizeCm: Double? = nil,
        fixedWidthCm: Double? = nil,
        fixedHeightCm: Double? = nil,
        textAlign: NodeTextAlign = .center,
        draw: Bool = false,
        fill: Bool = false,
        dropShadow: Bool = false,
        shape: NodeShapeKind = .rectangle,
        anchor: NodeAnchor = .center,
        fitTargets: [String]? = nil,
        relativePlacement: NodeRelativePlacement? = nil,
        circleThrough: Coordinate? = nil
    ) {
        self.id = id
        self.at = at
        self.text = text
        self.innerSepCm = innerSepCm
        self.outerSepCm = outerSepCm
        self.minimumSizeCm = minimumSizeCm
        self.fixedWidthCm = fixedWidthCm
        self.fixedHeightCm = fixedHeightCm
        self.textAlign = textAlign
        self.draw = draw
        self.fill = fill
        self.dropShadow = dropShadow
        self.shape = shape
        self.anchor = anchor
        self.fitTargets = fitTargets
        self.relativePlacement = relativePlacement
        self.circleThrough = circleThrough
    }

    var placementAnchor: NodeAnchor {
        relativePlacement?.direction.selfAnchor ?? anchor
    }
}

public enum OrthoCornerKind: Sendable, Equatable {
    case horizontalFirst
    case verticalFirst
}

public enum PathAction: Sendable, Equatable {
    case draw
    case pathOnly
    case fill
    case fillDraw
    case clip
    case shade
    case shadeDraw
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
    /// Scales SVG-path coordinates (TikZ `scale=<dim>` on the same `\draw`).
    public var pathScaleCmPerUnit: Double?
    public var arrowStart: ArrowTipKind?
    public var arrowEnd: ArrowTipKind?
    public var arrowStartScale: Double?
    public var arrowEndScale: Double?
    public var dashed: Bool
    public var doublePath: Bool
    public var doubleDistanceCm: Double?
    public var shortenCm: Double?
    public var shade: ShadeSpec?
    public var pattern: PatternSpec?
    public var fillColor: RGBColor?
    public var pathFading: BuiltinFading?
    public var namePath: String?
    public var nameIntersections: NameIntersectionsSpec?
    public var applyDecoration: Bool
    public var decoration: PathDecorationKind?
    public init(
        action: PathAction = .draw,
        segments: [PathSegment],
        arrowStart: ArrowTipKind? = nil,
        arrowEnd: ArrowTipKind? = nil,
        arrowStartScale: Double? = nil,
        arrowEndScale: Double? = nil,
        dashed: Bool = false,
        doublePath: Bool = false,
        doubleDistanceCm: Double? = nil,
        shortenCm: Double? = nil,
        shade: ShadeSpec? = nil,
        pattern: PatternSpec? = nil,
        fillColor: RGBColor? = nil,
        pathFading: BuiltinFading? = nil,
        pathScaleCmPerUnit: Double? = nil,
        namePath: String? = nil,
        nameIntersections: NameIntersectionsSpec? = nil,
        applyDecoration: Bool = false,
        decoration: PathDecorationKind? = nil
    ) {
        self.action = action
        self.segments = segments
        self.pathScaleCmPerUnit = pathScaleCmPerUnit
        self.arrowStart = arrowStart
        self.arrowEnd = arrowEnd
        self.arrowStartScale = arrowStartScale
        self.arrowEndScale = arrowEndScale
        self.dashed = dashed
        self.doublePath = doublePath
        self.doubleDistanceCm = doubleDistanceCm
        self.shortenCm = shortenCm
        self.shade = shade
        self.pattern = pattern
        self.fillColor = fillColor
        self.pathFading = pathFading
        self.namePath = namePath
        self.nameIntersections = nameIntersections
        self.applyDecoration = applyDecoration
        self.decoration = decoration
    }
}

public struct NameIntersectionsSpec: Sendable, Equatable {
    public var of: [String]
    public var byPrefix: String

    public init(of: [String], byPrefix: String = "intersection") {
        self.of = of
        self.byPrefix = byPrefix
    }
}

public enum PictureDrawLayer: Sendable, Equatable {
    case main
    case background
    case foreground
}

public struct ScopeSpec: Sendable {
    public var transforms: [PictureTransform]
    public var drawLayer: PictureDrawLayer
    public var localBoundingBox: String?
    public var children: [PictureElement]
    public init(
        transforms: [PictureTransform] = [],
        drawLayer: PictureDrawLayer = .main,
        localBoundingBox: String? = nil,
        children: [PictureElement]
    ) {
        self.transforms = transforms
        self.drawLayer = drawLayer
        self.localBoundingBox = localBoundingBox
        self.children = children
    }
}

public struct SpySpec: Sendable, Equatable {
    public var on: Coordinate
    public var lensAt: Coordinate
    public var magnification: Double
    public var sizeCm: Double
    public var lensDraw: Bool

    public init(
        on: Coordinate,
        lensAt: Coordinate,
        magnification: Double = 2,
        sizeCm: Double = 1,
        lensDraw: Bool = true
    ) {
        self.on = on
        self.lensAt = lensAt
        self.magnification = magnification
        self.sizeCm = sizeCm
        self.lensDraw = lensDraw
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
    public var matrixOfNodes: Bool

    public init(rows: [[String]], columnSepCm: Double? = nil, rowSepCm: Double? = nil, matrixOfNodes: Bool = false) {
        self.rows = rows
        self.columnSepCm = columnSepCm
        self.rowSepCm = rowSepCm
        self.matrixOfNodes = matrixOfNodes
    }
}

public struct AnglePicSpec: Sendable, Equatable {
    public var legStart: String
    public var vertex: String
    public var legEnd: String
    public var radiusCm: Double
    public var draw: Bool

    public init(
        legStart: String,
        vertex: String,
        legEnd: String,
        radiusCm: Double = 0.25,
        draw: Bool = true
    ) {
        self.legStart = legStart
        self.vertex = vertex
        self.legEnd = legEnd
        self.radiusCm = radiusCm
        self.draw = draw
    }
}

public enum DatavisStyle: Sendable, Equatable {
    case pointsOnly
    case scatter
    case line
    case bar
}

public struct DatavisPoint: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct GraphNodeStyle: Sendable, Equatable {
    public var draw: Bool
    public var fill: Bool
    public var shape: NodeShapeKind

    public init(draw: Bool = false, fill: Bool = false, shape: NodeShapeKind = .rectangle) {
        self.draw = draw
        self.fill = fill
        self.shape = shape
    }
}

public enum GraphLayoutKind: Sendable, Equatable {
    case chain
    case layered
    case necklace
}

public struct GraphEdgeDecl: Sendable, Equatable {
    public var from: String
    public var to: String
    public var label: String?

    public init(from: String, to: String, label: String? = nil) {
        self.from = from
        self.to = to
        self.label = label
    }
}

public struct GraphSpec: Sendable, Equatable {
    public var layout: GraphLayoutKind
    public var nodeStyle: GraphNodeStyle
    public var edges: [GraphEdgeDecl]

    public init(layout: GraphLayoutKind, nodeStyle: GraphNodeStyle, edges: [GraphEdgeDecl]) {
        self.layout = layout
        self.nodeStyle = nodeStyle
        self.edges = edges
    }
}

public struct TreeChildSpec: Sendable, Equatable {
    public var text: String
    public var children: [TreeChildSpec]

    public init(text: String, children: [TreeChildSpec] = []) {
        self.text = text
        self.children = children
    }
}

public struct TreeSpec: Sendable, Equatable {
    public var rootText: String
    public var children: [TreeChildSpec]
    public var growDown: Bool
    public var levelDistanceCm: Double
    public var siblingDistanceCm: Double
    public var mindmap: Bool
    public var mindmapLevelDistanceCm: Double
    public var nodeDraw: Bool

    public init(
        rootText: String,
        children: [TreeChildSpec] = [],
        growDown: Bool = true,
        levelDistanceCm: Double = 1.5,
        siblingDistanceCm: Double = 1.5,
        mindmap: Bool = false,
        mindmapLevelDistanceCm: Double = 1.5,
        nodeDraw: Bool = false
    ) {
        self.rootText = rootText
        self.children = children
        self.growDown = growDown
        self.levelDistanceCm = levelDistanceCm
        self.siblingDistanceCm = siblingDistanceCm
        self.mindmap = mindmap
        self.mindmapLevelDistanceCm = mindmapLevelDistanceCm
        self.nodeDraw = nodeDraw
    }
}

public struct DatavisSpec: Sendable {
    public var xMin: Double
    public var xMax: Double
    public var xStep: Double
    public var yMin: Double
    public var yMax: Double
    public var yStep: Double
    public var points: [DatavisPoint]
    public var styles: [DatavisStyle]

    public init(
        xMin: Double = 0,
        xMax: Double = 1,
        xStep: Double = 1,
        yMin: Double = 0,
        yMax: Double = 1,
        yStep: Double = 1,
        points: [DatavisPoint] = [],
        styles: [DatavisStyle] = []
    ) {
        self.xMin = xMin
        self.xMax = xMax
        self.xStep = xStep
        self.yMin = yMin
        self.yMax = yMax
        self.yStep = yStep
        self.points = points
        self.styles = styles
    }
}

public enum PictureElement: Sendable {
    case declarePattern(DeclarePatternSpec)
    case scope(ScopeSpec)
    case path(PathSpec)
    case node(NodeSpec)
    case fitNode(FitNodeSpec)
    case matrix(MatrixOfNodesSpec)
    case foreach(ForeachSpec)
    case anglePic(AnglePicSpec)
    case spy(SpySpec)
    case datavis(DatavisSpec)
    case graph(GraphSpec)
    case tree(TreeSpec)
}