import Foundation

public enum PlotCurveKind: Sendable, Equatable {
    case identity
    case sin
}

public struct PlotSpec: Sendable, Equatable {
    public var domainStart: Double
    public var domainEnd: Double
    public var samples: Int
    public var kind: PlotCurveKind

    public init(domainStart: Double, domainEnd: Double, samples: Int, kind: PlotCurveKind) {
        self.domainStart = domainStart
        self.domainEnd = domainEnd
        self.samples = max(samples, 2)
        self.kind = kind
    }
}

enum PicturePlot {
    static func sample(_ spec: PlotSpec, transform: Affine2D) -> [PointCM] {
        let n = spec.samples
        var pts: [PointCM] = []
        for i in 0..<n {
            let t = Double(i) / Double(n - 1)
            let x = spec.domainStart + (spec.domainEnd - spec.domainStart) * t
            let y: Double
            switch spec.kind {
            case .identity: y = x
            case .sin: y = sin(x)
            }
            pts.append(transform.apply(PointCM(x: x, y: y)))
        }
        return pts
    }
}