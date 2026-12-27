import Foundation

public enum PicturePaint {
    public static func mathBox(from program: DrawingProgram, lineWidthPt: Double = 0.6) -> MathBox {
        var draws: [MathDraw] = []
        var minX = 0.0, minY = 0.0, maxX = 0.0, maxY = 0.0
        if !program.bbox.minX.isInfinite {
            minX = program.bbox.minX
            minY = program.bbox.minY
            maxX = program.bbox.maxX
            maxY = program.bbox.maxY
        }
        let ox = minX
        let oy = minY
        let cmToPt = 72.0 / 2.54
        func xPt(_ x: Double) -> Double { (x - ox) * cmToPt }
        func yPt(_ y: Double) -> Double { (maxY - y) * cmToPt }

        for command in program.commands {
            switch command {
            case .strokePolyline(let pts, let lw, let dashed):
                let w = lw > 0 ? lw * cmToPt : lineWidthPt
                for i in 1..<pts.count {
                    let a = pts[i - 1]
                    let b = pts[i]
                    draws.append(MathDraw(
                        kind: .line(x2: xPt(b.x), y2: yPt(b.y), thickness: w, dashed: dashed),
                        x: xPt(a.x),
                        y: yPt(a.y)
                    ))
                }
            case .pushTransform, .popTransform, .pushClip, .popClip, .fillPath:
                break
            }
        }
        let width = max((maxX - minX) * cmToPt, 1)
        let height = max((maxY - minY) * cmToPt, 1)
        return MathBox(width: width, height: height, depth: 0, italic: 0, draws: draws)
    }
}