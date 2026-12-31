import Foundation

public struct PlacedGlyph: Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var size: Double
    public var ruby: Bool
    public var invisible: Bool = false
    public var role: FontRole = .jpSerif
    public var color: (Double, Double, Double)? = nil
    /// Clockwise degrees from trim coordinates; Latin in vertical lines uses −90 (JIS 4.7).
    public var rotationDeg: Double = 0
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedImage: Sendable {
    public var path: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var pdf: Bool = false
}

public struct PlacedRule: Sendable {
    public var x1: Double
    public var y: Double
    public var x2: Double
    public var y2: Double? = nil
    public var thickness: Double = 0.6
    public var dashed: Bool = false
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedFill: Sendable {
    public var points: [(x: Double, y: Double)]
    public var paint: MathFillPaint = .solid
    public var clip: [[(x: Double, y: Double)]] = []
}

public struct PlacedPage: Sendable {
    public var glyphs: [PlacedGlyph]
    public var rules: [PlacedRule]
    public var fills: [PlacedFill] = []
    public var images: [PlacedImage] = []
}

public struct OverfullBox: Sendable {
    public var pageIndex: Int
    public var x: Double
    public var y: Double
    public var width: Double
    public var measureMax: Double
    public var kind: String

    public init(pageIndex: Int, x: Double, y: Double, width: Double, measureMax: Double, kind: String) {
        self.pageIndex = pageIndex
        self.x = x
        self.y = y
        self.width = width
        self.measureMax = measureMax
        self.kind = kind
    }
}

public struct LayoutResult: Sendable {
    public var pages: [PlacedPage]
    public var pageWidth: Double
    public var pageHeight: Double
    public var columns: Int
    public var blockProgression: BlockProgression = .horizontal
    public var overfullBoxes: [OverfullBox] = []
    public var decisionsIndependentOfPDF: Bool = true
    public var pageBoxes: PageBoxSet = PageBoxSet(
        mediaWidthPt: 595.28,
        mediaHeightPt: 841.89,
        trimWidthPt: 595.28,
        trimHeightPt: 841.89
    )
}

public struct LayoutOptions: Sendable {
    public var paper: String?
    public var columns: Int?
    public var marginTopMM: Double?
    public var marginBottomMM: Double?
    public var marginLeftMM: Double?
    public var marginRightMM: Double?
    public var columnGapMM: Double?
    public var fontSize: Double = 10.5
    public var lineHeight: Double = 16.5
    public var titleSize: Double = 16.02
    public var authorSize: Double = 10.5
    public var markSize: Double = 7.02
    public var noteSize: Double = 9
    public init() {}
}
