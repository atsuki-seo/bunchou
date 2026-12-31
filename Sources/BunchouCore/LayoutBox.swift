import Foundation

/// Width, height, depth, and span of a figure or table, measured before placement.
struct LayoutBox: Sendable {
    public var width: Double
    public var height: Double
    public var depth: Double
    public var span: Bool
    public var content: LayoutBoxContent

    public var totalHeight: Double { height + depth }

    public init(width: Double, height: Double, depth: Double, span: Bool, content: LayoutBoxContent) {
        self.width = width
        self.height = height
        self.depth = depth
        self.span = span
        self.content = content
    }
}

enum LayoutBoxContent: Sendable {
    case raster(path: String)
    case drawing(MathBox, scale: Double)
    case table(TableLayout.Geometry)
}

public enum FigureWidthSpec: Sendable, Equatable {
    case unspecified
    case points(Double)
    case columnWidth
    case textWidth
}

public enum CaptionSide: String, Sendable, Equatable {
    case above
    case below
}
