import Foundation

enum PictureTransformBuilder {
    static func affine(for transforms: [PictureTransform]) -> Affine2D {
        var m = Affine2D.identity
        for t in transforms {
            switch t {
            case .shift(let x, let xu, let y, let yu):
                m = m.concat(.shift(dx: xu.toCentimeters(x), dy: yu.toCentimeters(y)))
            case .xShift(let v, let u):
                m = m.concat(.shift(dx: u.toCentimeters(v), dy: 0))
            case .yShift(let v, let u):
                m = m.concat(.shift(dx: 0, dy: u.toCentimeters(v)))
            case .rotate(let degrees):
                m = m.concat(.rotate(degrees: degrees))
            case .scale(let x, let y):
                m = m.concat(.scale(sx: x, sy: y))
            }
        }
        return m
    }
}

enum PictureNodeMetrics {
    /// TikZ default inner sep is 0.3333em at a 10pt body.
    static let defaultInnerSepCm = 0.3333 * 10.0 * 2.54 / 72.0

    static func box(for spec: NodeSpec, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) -> (width: Double, height: Double) {
        if let fw = spec.fixedWidthCm, let fh = spec.fixedHeightCm {
            return (fw, fh)
        }
        let trimmed = spec.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let inner = spec.innerSepCm > 0 || spec.circleThrough != nil
            ? spec.innerSepCm
            : PictureNodeMetrics.defaultInnerSepCm
        let metrics = LabelMeasure.metrics(for: trimmed, measurer: measurer, innerSepCm: inner, bodyCm: 0.25)
        var w = metrics.widthCm + spec.outerSepCm * 2
        var h = metrics.heightCm + spec.outerSepCm * 2
        if trimmed.isEmpty, spec.draw || spec.fill {
            w = max(w, inner * 2 + 0.08)
            h = max(h, inner * 2 + 0.08)
        }
        if let minSide = spec.minimumSizeCm {
            w = max(w, minSide)
            h = max(h, minSide)
        }
        return (w, h)
    }

    static func box(for text: String, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) -> (width: Double, height: Double) {
        box(for: NodeSpec(at: .cartesian(x: 0, y: 0, unit: .centimeter), text: text), measurer: measurer)
    }

    static func includeNodeBBox(at center: PointCM, spec: NodeSpec, into bbox: inout DrawingBBox, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) {
        let box = box(for: spec, measurer: measurer)
        if box.width == 0 { bbox.include(x: center.x, y: center.y); return }
        let hx = box.width / 2
        let hy = box.height / 2
        bbox.include(x: center.x - hx, y: center.y - hy)
        bbox.include(x: center.x + hx, y: center.y + hy)
    }

    static func includeNodeBBox(at center: PointCM, text: String, into bbox: inout DrawingBBox, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) {
        includeNodeBBox(at: center, spec: NodeSpec(at: .cartesian(x: 0, y: 0, unit: .centimeter), text: text), into: &bbox, measurer: measurer)
    }

    static func borderBox(at placement: PointCM, spec: NodeSpec, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) -> DrawingBBox {
        let metrics = box(for: spec, measurer: measurer)
        let center = NodeAnchor.centerFromPlacement(
            placement,
            anchor: spec.placementAnchor,
            width: metrics.width,
            height: metrics.height
        )
        let hx = metrics.width / 2
        let hy = metrics.height / 2
        return DrawingBBox(
            minX: center.x - hx,
            minY: center.y - hy,
            maxX: center.x + hx,
            maxY: center.y + hy
        )
    }

    static func borderPoint(
        center: PointCM,
        width: Double,
        height: Double,
        shape: NodeShapeKind,
        toward other: PointCM
    ) -> PointCM {
        let cx = center.x
        let cy = center.y
        let dx = other.x - cx
        let dy = other.y - cy
        if abs(dx) < 1e-9, abs(dy) < 1e-9 {
            return center
        }
        let hx = width / 2
        let hy = height / 2
        switch shape {
        case .circle:
            let r = min(hx, hy)
            let len = max(hypot(dx, dy), 1e-9)
            return PointCM(x: cx + dx / len * r, y: cy + dy / len * r)
        default:
            let tx = abs(dx) > 1e-9 ? hx / abs(dx) : .infinity
            let ty = abs(dy) > 1e-9 ? hy / abs(dy) : .infinity
            let t = min(tx, ty)
            return PointCM(x: cx + dx * t, y: cy + dy * t)
        }
    }
}