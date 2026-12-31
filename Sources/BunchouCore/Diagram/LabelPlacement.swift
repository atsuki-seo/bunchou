import Foundation

public struct LabelMetrics: Sendable, Equatable {
    public var text: String
    public var widthCm: Double
    public var heightCm: Double
    public var sizePt: Double

    public init(text: String, widthCm: Double, heightCm: Double, sizePt: Double) {
        self.text = text
        self.widthCm = widthCm
        self.heightCm = heightCm
        self.sizePt = sizePt
    }
}

public enum LabelSeat: Sendable, Equatable {
    case inside
    case below
    case vicinity
    case nearEdge
}

public struct LabelPlacement: Sendable, Equatable {
    public var metrics: LabelMetrics
    public var seat: LabelSeat
    public var origin: PointCM

    public init(metrics: LabelMetrics, seat: LabelSeat, origin: PointCM) {
        self.metrics = metrics
        self.seat = seat
        self.origin = origin
    }
}

public enum LabelMeasure {
    public static let cmToPt = 72.0 / 2.54
    public static let umlInnerSepCm = 0.02
    public static let umlGlyphBodyCm = 0.25
    public static let actorIconHeightCm = 1.28
    public static let actorNameGapCm = 0.10

    fileprivate static let fontsLock = NSLock()
    fileprivate static let fonts: FontSetMeasurer? = {
        guard let set = FontLocator.defaultSet(), let m = FontSetMeasurer(set: set) else { return nil }
        return m
    }()

    public static func sharedMathMeasurer() -> TextMeasuring {
        MathRoleMeasurer()
    }

    public static func paintSizePt(heightCm: Double) -> Double {
        min(heightCm * cmToPt * 0.85, 9)
    }

    public static func metrics(
        for text: String,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer(),
        innerSepCm: Double = umlInnerSepCm,
        bodyCm: Double = umlGlyphBodyCm
    ) -> LabelMetrics {
        let trimmed = text
        let pad = innerSepCm * 2
        let heightCm = (trimmed.isEmpty ? 0 : bodyCm) + pad
        let sizePt = paintSizePt(heightCm: heightCm)
        let widthPt = trimmed.unicodeScalars.reduce(0.0) { $0 + measurer.advance(of: $1, size: sizePt) }
        let widthCm = widthPt / cmToPt + pad
        return LabelMetrics(text: trimmed, widthCm: max(widthCm, trimmed.isEmpty ? 0 : innerSepCm * 2 + 0.08), heightCm: heightCm, sizePt: sizePt)
    }

    public static func packageTabHeightCm(name: LabelMetrics) -> Double {
        max(0.28, name.heightCm + 0.08)
    }

    public static func textWidthCm(_ text: String, measurer: TextMeasuring, sizePt: Double, innerSepCm: Double = 0) -> Double {
        let widthPt = text.unicodeScalars.reduce(0.0) { $0 + measurer.advance(of: $1, size: sizePt) }
        return widthPt / cmToPt + innerSepCm * 2
    }

    public static func ellipseSizeFitting(labelW: Double, labelH: Double, padX: Double, padY: Double, innerSep: Double) -> (width: Double, height: Double) {
        let lw = labelW + innerSep * 2
        let lh = labelH + innerSep * 2
        var w = max(lw + padX * 2, 1.0)
        var h = max(lh + padY * 2, 0.6)
        func fits(_ ew: Double, _ eh: Double) -> Bool {
            let rx = ew / 2
            let ry = eh / 2
            let hw = lw / 2
            let hh = lh / 2
            return (hw * hw) / (rx * rx) + (hh * hh) / (ry * ry) <= 1.0
        }
        var guardLoops = 0
        while !fits(w, h), guardLoops < 200 {
            if w / max(h, 0.01) < lw / max(lh, 0.01) {
                w += 0.08
            } else {
                h += 0.08
            }
            guardLoops += 1
        }
        return (w, h)
    }

    public static func diamondSizeFitting(labelW: Double, labelH: Double, padX: Double, padY: Double, innerSep: Double) -> (width: Double, height: Double) {
        let lw = labelW + innerSep * 2
        let lh = labelH + innerSep * 2
        var w = max(lw + padX * 2, 0.9)
        var h = max(lh + padY * 2, 0.7)
        func fits(_ dw: Double, _ dh: Double) -> Bool {
            let rx = dw / 2
            let ry = dh / 2
            let hw = lw / 2
            let hh = lh / 2
            return hw / rx + hh / ry <= 1.0
        }
        var guardLoops = 0
        while !fits(w, h), guardLoops < 200 {
            w += 0.08
            h += 0.08
            guardLoops += 1
        }
        return (w, h)
    }

    public static func ellipseContainsLabel(labelW: Double, labelH: Double, innerSep: Double, ellipseW: Double, ellipseH: Double) -> Bool {
        let lw = labelW + innerSep * 2
        let lh = labelH + innerSep * 2
        let rx = ellipseW / 2
        let ry = ellipseH / 2
        let hw = lw / 2
        let hh = lh / 2
        return (hw * hw) / (rx * rx) + (hh * hh) / (ry * ry) <= 1.0
    }

}

private struct MathRoleMeasurer: TextMeasuring {
    func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        LabelMeasure.fontsLock.lock()
        defer { LabelMeasure.fontsLock.unlock() }
        if let fonts = LabelMeasure.fonts {
            return fonts.advance(of: scalar, size: size, role: .math)
        }
        return size * 0.5
    }

    func glyphIndex(of scalar: Unicode.Scalar) -> Int { 0 }
}