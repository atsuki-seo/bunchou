import Foundation

public enum PicturePaint {
    public static func mathBox(
        from program: DrawingProgram,
        lineWidthPt: Double = 0.6,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()
    ) -> MathBox {
        var draws: [MathDraw] = []
        var fillPolys: [MathFillPoly] = []
        var clipStack: [[(x: Double, y: Double)]] = []
        func mappedClip() -> [[(x: Double, y: Double)]] {
            clipStack
        }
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
        func yPt(_ y: Double) -> Double { (y - oy) * cmToPt }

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
                        y: yPt(a.y),
                        clip: mappedClip()
                    ))
                }
            case .arrowHead(let at, let dir, let kind, let lw):
                let shaft = PictureArrow.Shaft(
                    sx: at.x - dir.x,
                    sy: at.y - dir.y,
                    ex: at.x,
                    ey: at.y,
                    ux: dir.x,
                    uy: dir.y
                )
                let pad = PictureArrow.tipPadCm(kind)
                let pts = PictureArrow.headPoints(tip: at, shaft: shaft, kind: kind, sizeCm: pad)
                let w = max(lw * cmToPt, lineWidthPt)
                for i in 1..<pts.count {
                    let a = pts[i - 1]
                    let b = pts[i]
                    draws.append(MathDraw(
                        kind: .line(x2: xPt(b.x), y2: yPt(b.y), thickness: w, dashed: false),
                        x: xPt(a.x),
                        y: yPt(a.y),
                        clip: mappedClip()
                    ))
                }
            case .textNode(let at, let text, let widthCm, let heightCm, let align):
                guard !text.isEmpty else { continue }
                let sizePt = LabelMeasure.paintSizePt(heightCm: heightCm)
                let wPt = widthCm * cmToPt
                let textWPt = text.unicodeScalars.reduce(0.0) { $0 + measurer.advance(of: $1, size: sizePt) }
                let textW = max(textWPt, sizePt * 0.4)
                let cx = xPt(at.x)
                let left: Double
                if wPt <= textW * 1.05 {
                    left = cx - textW / 2
                } else {
                    switch align {
                    case .left: left = cx - wPt / 2
                    case .right: left = cx + wPt / 2 - textW
                    case .center: left = cx - textW / 2
                    }
                }
                let baseline = yPt(at.y) - sizePt * 0.35
                draws.append(MathDraw(
                    kind: .glyph(text: text, role: .math, size: sizePt),
                    x: left,
                    y: baseline,
                    clip: mappedClip()
                ))
            case .fillPath(let pts, _):
                guard pts.count >= 3 else { break }
                let mapped = pts.map { (x: xPt($0.x), y: yPt($0.y)) }
                fillPolys.append(MathFillPoly(points: mapped, paint: .solid, clip: mappedClip()))
            case .shadePath(let pts, let shade):
                guard pts.count >= 3 else { break }
                let mapped = pts.map { (x: xPt($0.x), y: yPt($0.y)) }
                fillPolys.append(MathFillPoly(points: mapped, paint: .shade(shade), clip: mappedClip()))
            case .fadeFill(let pts, let color, let fading):
                guard pts.count >= 3 else { break }
                let mapped = pts.map { (x: xPt($0.x), y: yPt($0.y)) }
                fillPolys.append(MathFillPoly(points: mapped, paint: .fading(color, fading), clip: mappedClip()))
            case .patternFill(let pts, let tile, let color):
                guard pts.count >= 3 else { break }
                let mapped = pts.map { (x: xPt($0.x), y: yPt($0.y)) }
                fillPolys.append(MathFillPoly(points: mapped, paint: .pattern(tile, color), clip: mappedClip()))
            case .pushTransform, .popTransform:
                break
            case .pushClip(let pts):
                clipStack.append(pts.map { (x: xPt($0.x), y: yPt($0.y)) })
            case .popClip:
                if !clipStack.isEmpty { clipStack.removeLast() }
            }
        }
        let width = max((maxX - minX) * cmToPt, 1)
        let height = max((maxY - minY) * cmToPt, 1)
        return MathBox(width: width, height: height, depth: 0, italic: 0, draws: draws, fills: fillPolys)
    }
}