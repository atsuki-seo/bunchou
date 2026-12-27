import Foundation

public enum PictureLower {
    public static func lower(_ picture: PicturePicture) -> DrawingProgram {
        var commands: [DrawingCommand] = []
        var bbox = DrawingBBox.empty
        var transform = Affine2D.identity
        lowerElements(picture.body, into: &commands, bbox: &bbox, transform: &transform, foreachEnv: [:])
        return DrawingProgram(commands: commands, bbox: bbox)
    }

    private static func lowerElements(
        _ elements: [PictureElement],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        transform: inout Affine2D,
        foreachEnv: [String: String]
    ) {
        for element in elements {
            switch element {
            case .scope(let scope):
                let local = PictureTransformBuilder.affine(for: scope.transforms)
                let saved = transform
                transform = transform.concat(local)
                lowerElements(scope.children, into: &commands, bbox: &bbox, transform: &transform, foreachEnv: foreachEnv)
                transform = saved
            case .path(let path):
                lowerPath(path, into: &commands, bbox: &bbox, transform: transform)
            case .foreach(let loop):
                for value in loop.values {
                    var env = foreachEnv
                    env[loop.variable] = value
                    let expanded = expandForeachSource(loop.bodySource, variable: loop.variable, value: value)
                    if let picture = try? PictureParse.parsePictureSource(expanded) {
                        lowerElements(picture.body, into: &commands, bbox: &bbox, transform: &transform, foreachEnv: env)
                    }
                }
            case .node(let id, let at, let text):
                _ = id
                let center = transform.apply(resolve(at))
                let metrics = PictureNodeMetrics.box(for: text)
                PictureNodeMetrics.includeNodeBBox(at: center, text: text, into: &bbox)
                commands.append(.textNode(at: center, text: text, widthCm: metrics.width, heightCm: metrics.height))
            case .matrix(let matrix):
                PictureMatrix.lower(matrix, transform: transform, into: &commands, bbox: &bbox)
            }
        }
    }

    private static func lowerPath(_ spec: PathSpec, into commands: inout [DrawingCommand], bbox: inout DrawingBBox, transform: Affine2D) {
        var current: PointCM?
        var poly: [PointCM] = []
        for segment in spec.segments {
            switch segment {
            case .move(let coord):
                let p = transform.apply(resolve(coord))
                current = p
                poly = [p]
            case .line(let coord):
                let p = transform.apply(resolve(coord))
                if current == nil { current = p; poly = [p] }
                poly.append(p)
                current = p
            case .relativeLine(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                let d = resolveDelta(coord)
                let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
                if current == nil { poly = [transform.apply(PointCM(x: 0, y: 0))] }
                poly.append(p)
                current = p
            case .horizontal(let v, let unit):
                let base = current ?? PointCM(x: 0, y: 0)
                let p = transform.apply(PointCM(x: base.x + unit.toCentimeters(v), y: base.y))
                if current == nil { poly = [base] }
                poly.append(p)
                current = p
            case .vertical(let v, let unit):
                let base = current ?? PointCM(x: 0, y: 0)
                let p = transform.apply(PointCM(x: base.x, y: base.y + unit.toCentimeters(v)))
                if current == nil { poly = [base] }
                poly.append(p)
                current = p
            case .orthoCorner(let coord, let kind):
                let target = transform.apply(resolve(coord))
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                switch kind {
                case .horizontalFirst:
                    let mid = PointCM(x: target.x, y: base.y)
                    poly.append(mid)
                    poly.append(target)
                case .verticalFirst:
                    let mid = PointCM(x: base.x, y: target.y)
                    poly.append(mid)
                    poly.append(target)
                }
                current = target
            case .rectangle(let coord):
                let opposite = transform.apply(resolve(coord))
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                let minX = min(base.x, opposite.x)
                let maxX = max(base.x, opposite.x)
                let minY = min(base.y, opposite.y)
                let maxY = max(base.y, opposite.y)
                let corners = [
                    PointCM(x: minX, y: minY),
                    PointCM(x: maxX, y: minY),
                    PointCM(x: maxX, y: maxY),
                    PointCM(x: minX, y: maxY),
                ]
                poly.append(contentsOf: corners)
                poly.append(corners[0])
                current = corners[0]
            case .close:
                if let first = poly.first, poly.count >= 2 {
                    poly.append(first)
                    current = first
                }
            }
        }
        guard poly.count >= 2 else { return }
        let lineWidth = 0.04
        var strokePoly = poly
        var start = poly[poly.count - 2]
        var end = poly[poly.count - 1]
        if let tip = spec.arrowEnd {
            let pad = PictureArrow.tipPadCm(tip)
            let shaft = PictureArrow.shorten(x1: start.x, y1: start.y, x2: end.x, y2: end.y, padCm: pad)
            strokePoly[strokePoly.count - 1] = PointCM(x: shaft.ex, y: shaft.ey)
            end = PointCM(x: shaft.ex, y: shaft.ey)
            commands.append(.arrowHead(
                at: poly[poly.count - 1],
                direction: PointCM(x: shaft.ux, y: shaft.uy),
                kind: tip,
                lineWidth: lineWidth
            ))
            for p in PictureArrow.headPoints(tip: poly[poly.count - 1], shaft: shaft, kind: tip, sizeCm: pad) {
                bbox.include(x: p.x, y: p.y)
            }
        }
        if let tip = spec.arrowStart {
            let a = strokePoly[0]
            let b = strokePoly[1]
            let pad = PictureArrow.tipPadCm(tip)
            let shaft = PictureArrow.shorten(x1: b.x, y1: b.y, x2: a.x, y2: a.y, padCm: pad)
            strokePoly[0] = PointCM(x: shaft.ex, y: shaft.ey)
            commands.append(.arrowHead(
                at: a,
                direction: PointCM(x: -shaft.ux, y: -shaft.uy),
                kind: tip,
                lineWidth: lineWidth
            ))
            for p in PictureArrow.headPoints(tip: a, shaft: shaft, kind: tip, sizeCm: pad) {
                bbox.include(x: p.x, y: p.y)
            }
        }
        for p in strokePoly {
            bbox.include(x: p.x, y: p.y)
        }
        switch spec.action {
        case .draw, .fillDraw:
            commands.append(.strokePolyline(strokePoly, lineWidth: lineWidth, dashed: spec.dashed))
        case .fill:
            var fillPoly = poly
            if let first = fillPoly.first, fillPoly.last != first { fillPoly.append(first) }
            commands.append(.fillPath(fillPoly, fillRule: .nonzero))
        case .clip, .shade, .pattern:
            break
        }
    }

    static func resolve(_ coord: Coordinate) -> PointCM {
        switch coord {
        case .cartesian(let x, let y, let unit):
            return PointCM(x: unit.toCentimeters(x), y: unit.toCentimeters(y))
        case .polar(let angleDegrees, let radius, let radiusUnit):
            let rad = angleDegrees * .pi / 180
            let r = radiusUnit.toCentimeters(radius)
            return PointCM(x: r * cos(rad), y: r * sin(rad))
        }
    }

    private static func expandForeachSource(_ source: String, variable: String, value: String) -> String {
        source.replacingOccurrences(of: "\\\(variable)", with: value)
    }

    static func resolveDelta(_ coord: Coordinate) -> PointCM {
        switch coord {
        case .cartesian(let x, let y, let unit):
            return PointCM(x: unit.toCentimeters(x), y: unit.toCentimeters(y))
        case .polar(let angleDegrees, let radius, let radiusUnit):
            return resolve(.polar(angleDegrees: angleDegrees, radius: radius, radiusUnit: radiusUnit))
        }
    }
}