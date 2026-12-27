import Foundation

enum PictureCalc {
    static func oblique3D(x: Double, y: Double, z: Double) -> PointCM {
        PointCM(x: x - 0.5 * z, y: y + 0.35 * z)
    }

    static func project(point p: PointCM, ontoLineFrom a: PointCM, to b: PointCM) -> PointCM {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        guard len2 > 1e-12 else { return a }
        let t = ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2
        return PointCM(x: a.x + t * dx, y: a.y + t * dy)
    }

    static func pointAlongPolyline(_ points: [PointCM], fraction: Double) -> PointCM? {
        guard points.count >= 2 else { return points.first }
        var lengths: [Double] = [0]
        var total = 0.0
        for i in 1..<points.count {
            let d = hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
            total += d
            lengths.append(total)
        }
        guard total > 1e-12 else { return points[0] }
        let target = max(0, min(1, fraction)) * total
        for i in 1..<points.count {
            if target <= lengths[i] {
                let seg = lengths[i] - lengths[i - 1]
                let t = seg > 1e-12 ? (target - lengths[i - 1]) / seg : 0
                let a = points[i - 1]
                let b = points[i]
                return PointCM(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
        }
        return points.last
    }
}