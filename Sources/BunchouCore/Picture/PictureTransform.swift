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
    static func box(for text: String) -> (width: Double, height: Double) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return (0, 0) }
        let w = max(0.22, Double(trimmed.count) * 0.38)
        return (w, 0.45)
    }

    static func includeNodeBBox(at center: PointCM, text: String, into bbox: inout DrawingBBox) {
        let box = box(for: text)
        if box.width == 0 { bbox.include(x: center.x, y: center.y); return }
        let hx = box.width / 2
        let hy = box.height / 2
        bbox.include(x: center.x - hx, y: center.y - hy)
        bbox.include(x: center.x + hx, y: center.y + hy)
    }
}