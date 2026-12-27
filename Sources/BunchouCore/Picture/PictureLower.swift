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
                    lowerElements(loop.body, into: &commands, bbox: &bbox, transform: &transform, foreachEnv: env)
                }
            case .node(let id, let at, let text):
                _ = id
                let center = transform.apply(resolve(at))
                let metrics = PictureNodeMetrics.box(for: text)
                PictureNodeMetrics.includeNodeBBox(at: center, text: text, into: &bbox)
                commands.append(.textNode(at: center, text: text, widthCm: metrics.width, heightCm: metrics.height))
            case .matrix:
                break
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
            case .close:
                if let first = poly.first, poly.count >= 2 {
                    poly.append(first)
                    current = first
                }
            }
        }
        guard poly.count >= 2 else { return }
        for p in poly {
            bbox.include(x: p.x, y: p.y)
        }
        switch spec.action {
        case .draw, .fillDraw:
            commands.append(.strokePolyline(poly, lineWidth: 0.4, dashed: false))
        case .fill:
            commands.append(.fillPath(poly, fillRule: .nonzero))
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

    static func resolveDelta(_ coord: Coordinate) -> PointCM {
        switch coord {
        case .cartesian(let x, let y, let unit):
            return PointCM(x: unit.toCentimeters(x), y: unit.toCentimeters(y))
        case .polar(let angleDegrees, let radius, let radiusUnit):
            return resolve(.polar(angleDegrees: angleDegrees, radius: radius, radiusUnit: radiusUnit))
        }
    }
}