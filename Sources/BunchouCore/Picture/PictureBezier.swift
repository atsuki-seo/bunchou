import Foundation

enum PictureBezier {
    static func sampleCubic(p0: PointCM, p1: PointCM, p2: PointCM, p3: PointCM, steps: Int = 20) -> [PointCM] {
        guard steps >= 1 else { return [p3] }
        var pts: [PointCM] = []
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            let u = 1 - t
            let x = u * u * u * p0.x + 3 * u * u * t * p1.x + 3 * u * t * t * p2.x + t * t * t * p3.x
            let y = u * u * u * p0.y + 3 * u * u * t * p1.y + 3 * u * t * t * p2.y + t * t * t * p3.y
            pts.append(PointCM(x: x, y: y))
        }
        return pts
    }

    static func sampleQuadratic(p0: PointCM, p1: PointCM, p2: PointCM, steps: Int = 16) -> [PointCM] {
        guard steps >= 1 else { return [p2] }
        var pts: [PointCM] = []
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            let u = 1 - t
            let x = u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x
            let y = u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y
            pts.append(PointCM(x: x, y: y))
        }
        return pts
    }

    static func sampleEllipse(center: PointCM, radiusX: Double, radiusY: Double, steps: Int = 32) -> [PointCM] {
        guard steps >= 4 else { return [center] }
        var pts: [PointCM] = []
        for i in 0..<steps {
            let theta = 2 * .pi * Double(i) / Double(steps)
            pts.append(PointCM(
                x: center.x + radiusX * cos(theta),
                y: center.y + radiusY * sin(theta)
            ))
        }
        if let first = pts.first { pts.append(first) }
        return pts
    }

    static func sampleCircle(center: PointCM, radius: Double, steps: Int = 32) -> [PointCM] {
        guard steps >= 4 else { return [center] }
        var pts: [PointCM] = []
        for i in 0..<steps {
            let theta = 2 * .pi * Double(i) / Double(steps)
            pts.append(PointCM(x: center.x + radius * cos(theta), y: center.y + radius * sin(theta)))
        }
        if let first = pts.first { pts.append(first) }
        return pts
    }
}