import Foundation

enum PictureGrid {
    static func lines(from base: PointCM, to opposite: PointCM, stepCm: Double = 1.0) -> [[PointCM]] {
        let minX = min(base.x, opposite.x)
        let maxX = max(base.x, opposite.x)
        let minY = min(base.y, opposite.y)
        let maxY = max(base.y, opposite.y)
        let step = max(stepCm, 1e-6)
        var runs: [[PointCM]] = []
        var y = minY
        while y <= maxY + 1e-9 {
            runs.append([PointCM(x: minX, y: y), PointCM(x: maxX, y: y)])
            y += step
        }
        var x = minX
        while x <= maxX + 1e-9 {
            runs.append([PointCM(x: x, y: minY), PointCM(x: x, y: maxY)])
            x += step
        }
        return runs
    }
}