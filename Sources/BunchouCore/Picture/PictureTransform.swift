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
    static func box(for spec: NodeSpec) -> (width: Double, height: Double) {
        let trimmed = spec.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pad = (spec.innerSepCm + spec.outerSepCm) * 2
        var w = max(0.22, Double(trimmed.count) * 0.38) + pad
        var h = (trimmed.isEmpty ? 0 : 0.45) + pad
        if let minSide = spec.minimumSizeCm {
            w = max(w, minSide)
            h = max(h, minSide)
        }
        return (w, h)
    }

    static func box(for text: String) -> (width: Double, height: Double) {
        box(for: NodeSpec(at: .cartesian(x: 0, y: 0, unit: .centimeter), text: text))
    }

    static func includeNodeBBox(at center: PointCM, spec: NodeSpec, into bbox: inout DrawingBBox) {
        let box = box(for: spec)
        if box.width == 0 { bbox.include(x: center.x, y: center.y); return }
        let hx = box.width / 2
        let hy = box.height / 2
        bbox.include(x: center.x - hx, y: center.y - hy)
        bbox.include(x: center.x + hx, y: center.y + hy)
    }

    static func includeNodeBBox(at center: PointCM, text: String, into bbox: inout DrawingBBox) {
        includeNodeBBox(at: center, spec: NodeSpec(at: .cartesian(x: 0, y: 0, unit: .centimeter), text: text), into: &bbox)
    }

    static func borderBox(at placement: PointCM, spec: NodeSpec) -> DrawingBBox {
        let metrics = box(for: spec)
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
}