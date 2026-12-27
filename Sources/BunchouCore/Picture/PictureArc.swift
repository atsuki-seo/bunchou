import Foundation

enum PictureArc {
    static func sample(
        from startPoint: PointCM,
        startDegrees: Double,
        endDegrees: Double,
        radiusX: Double,
        radiusY: Double,
        steps: Int = 24
    ) -> [PointCM] {
        let s = startDegrees * .pi / 180
        let center = PointCM(
            x: startPoint.x - radiusX * cos(s),
            y: startPoint.y - radiusY * sin(s)
        )
        if abs(endDegrees - startDegrees) < 1e-9 { return [] }
        var e = endDegrees
        if e < startDegrees { e += 360 }
        let count = max(steps, 4)
        var pts: [PointCM] = []
        for i in 1...count {
            let t = Double(i) / Double(count)
            let ang = (startDegrees + (e - startDegrees) * t) * .pi / 180
            pts.append(PointCM(
                x: center.x + radiusX * cos(ang),
                y: center.y + radiusY * sin(ang)
            ))
        }
        return pts
    }
}