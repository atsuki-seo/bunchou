import Foundation

enum PictureAngles {
    static func angleArcPoints(vertex: PointCM, towardA: PointCM, towardC: PointCM, radiusCm: Double) -> [PointCM] {
        let ax = towardA.x - vertex.x
        let ay = towardA.y - vertex.y
        let cx = towardC.x - vertex.x
        let cy = towardC.y - vertex.y
        let aLen = hypot(ax, ay)
        let cLen = hypot(cx, cy)
        guard aLen > 1e-9, cLen > 1e-9, radiusCm > 0 else { return [] }
        let startDeg = atan2(ay, ax) * 180 / .pi
        var endDeg = atan2(cy, cx) * 180 / .pi
        if endDeg < startDeg { endDeg += 360 }
        let start = PointCM(
            x: vertex.x + radiusCm * ax / aLen,
            y: vertex.y + radiusCm * ay / aLen
        )
        return PictureArc.sample(
            from: start,
            startDegrees: startDeg,
            endDegrees: endDeg,
            radiusX: radiusCm,
            radiusY: radiusCm
        )
    }
}