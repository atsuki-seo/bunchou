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
        }
    }
}