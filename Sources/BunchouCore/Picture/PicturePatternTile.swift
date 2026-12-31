import Foundation

/// Tiling pattern cell for PDF Type 1 patterns (patterns.meta Hatch and Lines).
public struct PatternTile: Sendable, Equatable {
    public struct Stroke: Sendable, Equatable {
        public var x1: Double
        public var y1: Double
        public var x2: Double
        public var y2: Double

        public init(x1: Double, y1: Double, x2: Double, y2: Double) {
            self.x1 = x1
            self.y1 = y1
            self.x2 = x2
            self.y2 = y2
        }
    }

    public struct Dot: Sendable, Equatable {
        public var cx: Double
        public var cy: Double
        public var radius: Double

        public init(cx: Double, cy: Double, radius: Double) {
            self.cx = cx
            self.cy = cy
            self.radius = radius
        }
    }

    public var bboxMinX: Double
    public var bboxMinY: Double
    public var bboxMaxX: Double
    public var bboxMaxY: Double
    public var xStep: Double
    public var yStep: Double
    public var xShift: Double
    public var yShift: Double
    public var angleDegrees: Double
    public var lineWidth: Double
    public var strokes: [Stroke]
    public var dots: [Dot]

    public init(
        bboxMinX: Double,
        bboxMinY: Double,
        bboxMaxX: Double,
        bboxMaxY: Double,
        xStep: Double,
        yStep: Double,
        xShift: Double = 0,
        yShift: Double = 0,
        angleDegrees: Double = 0,
        lineWidth: Double,
        strokes: [Stroke] = [],
        dots: [Dot] = []
    ) {
        self.bboxMinX = bboxMinX
        self.bboxMinY = bboxMinY
        self.bboxMaxX = bboxMaxX
        self.bboxMaxY = bboxMaxY
        self.xStep = xStep
        self.yStep = yStep
        self.xShift = xShift
        self.yShift = yShift
        self.angleDegrees = angleDegrees
        self.lineWidth = lineWidth
        self.strokes = strokes
        self.dots = dots
    }
}

/// Built-in `patterns.meta` catalog and legacy TikZ `patterns` library tiles.
public enum PatternTileCatalog {
    private static let ptToCm = 2.54 / 72.0

    public static var defaultMetaLineWidthCm: Double { 0.4 * ptToCm }
    public static var defaultMetaDistanceCm: Double { 3 * ptToCm }

    public static func resolve(
        name: String,
        options: [String: String],
        declared: [String: DeclaredPatternDefinition],
        defaultLineWidthCm: Double = defaultMetaLineWidthCm
    ) -> PatternTile {
        let key = name.trimmingCharacters(in: .whitespaces)
        if let decl = declared[key] ?? declared[key.lowercased()] {
            return instantiate(catalog: decl.catalogName, options: options, defaultLineWidthCm: defaultLineWidthCm)
        }
        switch key.lowercased() {
        case "north east lines", "north_east_lines":
            return legacyNorthEastLines(lineWidthCm: defaultLineWidthCm)
        case "dots":
            return legacyDots()
        case "grid":
            return legacyGrid(lineWidthCm: defaultLineWidthCm)
        case "lines":
            return metaLines(options: options, defaultLineWidthCm: defaultLineWidthCm)
        case "hatch":
            return metaHatch(options: options, defaultLineWidthCm: defaultLineWidthCm)
        default:
            return metaLines(options: options, defaultLineWidthCm: defaultLineWidthCm)
        }
    }

    public static func instantiate(
        catalog: String,
        options: [String: String],
        defaultLineWidthCm: Double
    ) -> PatternTile {
        switch catalog.trimmingCharacters(in: .whitespaces).lowercased() {
        case "hatch":
            return metaHatch(options: options, defaultLineWidthCm: defaultLineWidthCm)
        case "lines":
            return metaLines(options: options, defaultLineWidthCm: defaultLineWidthCm)
        default:
            return metaLines(options: options, defaultLineWidthCm: defaultLineWidthCm)
        }
    }

    private static func metaLines(options: [String: String], defaultLineWidthCm: Double) -> PatternTile {
        let p = metaParams(options: options, defaultLineWidthCm: defaultLineWidthCm)
        let half = p.distance / 2
        return PatternTile(
            bboxMinX: -half,
            bboxMinY: -half,
            bboxMaxX: half,
            bboxMaxY: half,
            xStep: p.distance,
            yStep: p.distance,
            xShift: p.xShift,
            yShift: p.yShift,
            angleDegrees: p.angle,
            lineWidth: p.lineWidth,
            strokes: [PatternTile.Stroke(x1: -half, y1: 0, x2: half, y2: 0)]
        )
    }

    private static func metaHatch(options: [String: String], defaultLineWidthCm: Double) -> PatternTile {
        let p = metaParams(options: options, defaultLineWidthCm: defaultLineWidthCm)
        let half = p.distance / 2
        return PatternTile(
            bboxMinX: -half,
            bboxMinY: -half,
            bboxMaxX: half,
            bboxMaxY: half,
            xStep: p.distance,
            yStep: p.distance,
            xShift: p.xShift,
            yShift: p.yShift,
            angleDegrees: p.angle,
            lineWidth: p.lineWidth,
            strokes: [
                PatternTile.Stroke(x1: -half, y1: 0, x2: half, y2: 0),
                PatternTile.Stroke(x1: 0, y1: -half, x2: 0, y2: half),
            ]
        )
    }

    private struct MetaParams {
        var distance: Double
        var angle: Double
        var xShift: Double
        var yShift: Double
        var lineWidth: Double
    }

    private static func metaParams(options: [String: String], defaultLineWidthCm: Double) -> MetaParams {
        let distance = parseLength(options["distance"]) ?? defaultMetaDistanceCm
        let angle = parseAngle(options["angle"]) ?? 0
        let xShift = parseLength(options["xshift"]) ?? 0
        let yShift = parseLength(options["yshift"]) ?? 0
        let lineWidth = parseLength(options["line width"]) ?? parseLength(options["lineWidth"]) ?? defaultLineWidthCm
        return MetaParams(
            distance: max(distance, 1e-6),
            angle: angle,
            xShift: xShift,
            yShift: yShift,
            lineWidth: max(lineWidth, 1e-6)
        )
    }

    private static func legacyNorthEastLines(lineWidthCm: Double) -> PatternTile {
        let d = 8 * ptToCm
        return PatternTile(
            bboxMinX: 0,
            bboxMinY: 0,
            bboxMaxX: d,
            bboxMaxY: d,
            xStep: d,
            yStep: d,
            lineWidth: lineWidthCm,
            strokes: [PatternTile.Stroke(x1: 0, y1: 0, x2: d, y2: d)]
        )
    }

    private static func legacyDots() -> PatternTile {
        let d = 8 * ptToCm
        let r = 0.4 * ptToCm
        return PatternTile(
            bboxMinX: 0,
            bboxMinY: 0,
            bboxMaxX: d,
            bboxMaxY: d,
            xStep: d,
            yStep: d,
            lineWidth: 0,
            dots: [PatternTile.Dot(cx: d / 2, cy: d / 2, radius: r)]
        )
    }

    private static func legacyGrid(lineWidthCm: Double) -> PatternTile {
        let d = 8 * ptToCm
        return PatternTile(
            bboxMinX: 0,
            bboxMinY: 0,
            bboxMaxX: d,
            bboxMaxY: d,
            xStep: d,
            yStep: d,
            lineWidth: 0.3 * ptToCm,
            strokes: [
                PatternTile.Stroke(x1: 0, y1: 0, x2: d, y2: 0),
                PatternTile.Stroke(x1: 0, y1: 0, x2: 0, y2: d),
            ]
        )
    }

    private static func parseLength(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let s = raw.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        for (suffix, factor) in [("mm", 0.1), ("cm", 1.0), ("pt", ptToCm), ("in", 2.54)] as [(String, Double)] {
            if s.hasSuffix(suffix) {
                guard let v = Double(String(s.dropLast(suffix.count))) else { return nil }
                return v * factor
            }
        }
        if let v = Double(s) { return v * ptToCm }
        return nil
    }

    private static func parseAngle(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let s = raw.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        if s.hasSuffix("deg") {
            return Double(String(s.dropLast(3)))
        }
        return Double(s)
    }
}

/// Declared pattern (`\pgfdeclarepattern` / `\tikzdeclarepattern`): catalog prototype only for Hatch and Lines.
public struct DeclaredPatternDefinition: Sendable, Equatable {
    public var catalogName: String

    public init(catalogName: String) {
        self.catalogName = catalogName
    }
}