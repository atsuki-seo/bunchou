import Foundation

enum PictureParabola {
    static func defaultControl(start: PointCM, end: PointCM) -> PointCM {
        let mx = (start.x + end.x) / 2
        let my = (start.y + end.y) / 2
        let dx = end.x - start.x
        let dy = end.y - start.y
        return PointCM(x: mx - dy / 2, y: my + dx / 2)
    }
}