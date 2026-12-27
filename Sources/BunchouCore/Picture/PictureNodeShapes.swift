import Foundation

enum PictureNodeShapes {
    static func outline(at center: PointCM, width: Double, height: Double, shape: NodeShapeKind) -> [PointCM] {
        let hx = width / 2
        let hy = height / 2
        switch shape {
        case .rectangle:
            let corners = [
                PointCM(x: center.x - hx, y: center.y - hy),
                PointCM(x: center.x + hx, y: center.y - hy),
                PointCM(x: center.x + hx, y: center.y + hy),
                PointCM(x: center.x - hx, y: center.y + hy),
            ]
            return corners + [corners[0]]
        case .circle:
            let r = min(hx, hy)
            return PictureBezier.sampleCircle(center: center, radius: r)
        case .ellipse:
            return PictureBezier.sampleEllipse(center: center, radiusX: hx, radiusY: hy)
        case .diamond:
            let corners = [
                PointCM(x: center.x, y: center.y + hy),
                PointCM(x: center.x + hx, y: center.y),
                PointCM(x: center.x, y: center.y - hy),
                PointCM(x: center.x - hx, y: center.y),
            ]
            return corners + [corners[0]]
        case .star:
            var pts: [PointCM] = []
            let outer = min(hx, hy)
            let inner = outer * 0.4
            for k in 0..<10 {
                let deg = -90.0 + Double(k) * 36.0
                let rad = deg * .pi / 180
                let r = k.isMultiple(of: 2) ? outer : inner
                pts.append(PointCM(x: center.x + r * cos(rad), y: center.y + r * sin(rad)))
            }
            if let first = pts.first { pts.append(first) }
            return pts
        }
    }
}