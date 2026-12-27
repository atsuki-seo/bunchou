import Foundation

public enum PictureLower {
    public static func lower(_ picture: PicturePicture) -> DrawingProgram {
        var commands: [DrawingCommand] = []
        var bbox = DrawingBBox.empty
        var transform = Affine2D.identity
        var clipStack: [ClipRect] = []
        lowerElements(picture.body, into: &commands, bbox: &bbox, transform: &transform, clipStack: &clipStack, foreachEnv: [:])
        return DrawingProgram(commands: commands, bbox: bbox)
    }

    private static func lowerElements(
        _ elements: [PictureElement],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        transform: inout Affine2D,
        clipStack: inout [ClipRect],
        foreachEnv: [String: String]
    ) {
        for element in elements {
            switch element {
            case .scope(let scope):
                let local = PictureTransformBuilder.affine(for: scope.transforms)
                let saved = transform
                transform = transform.concat(local)
                let clipDepth = clipStack.count
                lowerElements(scope.children, into: &commands, bbox: &bbox, transform: &transform, clipStack: &clipStack, foreachEnv: foreachEnv)
                while clipStack.count > clipDepth {
                    clipStack.removeLast()
                    commands.append(.popClip)
                }
                transform = saved
            case .path(let path):
                lowerPath(path, into: &commands, bbox: &bbox, transform: transform, clipStack: &clipStack)
            case .foreach(let loop):
                for row in loop.rows {
                    var env = foreachEnv
                    var expanded = loop.bodySource
                    for (idx, name) in loop.variables.enumerated() where idx < row.count {
                        env[name] = row[idx]
                        expanded = expanded.replacingOccurrences(of: "\\\(name)", with: row[idx])
                    }
                    if let picture = try? PictureParse.parsePictureSource(expanded) {
                        lowerElements(picture.body, into: &commands, bbox: &bbox, transform: &transform, clipStack: &clipStack, foreachEnv: env)
                    }
                }
            case .node(let spec):
                emitNode(
                    at: transform.apply(resolve(spec.at)),
                    spec: spec,
                    clipStack: clipStack,
                    into: &commands,
                    bbox: &bbox
                )
            case .matrix(let matrix):
                PictureMatrix.lower(matrix, transform: transform, into: &commands, bbox: &bbox)
            }
        }
    }

    private static func lowerPath(
        _ spec: PathSpec,
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        transform: Affine2D,
        clipStack: inout [ClipRect]
    ) {
        lowerAttachedNodes(
            spec.segments,
            transform: transform,
            clipStack: clipStack,
            into: &commands,
            bbox: &bbox
        )

        if spec.action == .clip {
            let poly = buildPolyline(spec.segments, transform: transform)
            guard poly.count >= 2 else { return }
            var closed = poly
            if let first = closed.first, closed.last != first { closed.append(first) }
            if let rect = ClipRect.fromPoints(closed) {
                clipStack.append(rect)
            }
            commands.append(.pushClip(closed))
            return
        }

        let lineWidth = 0.04
        let runs = buildStrokeRuns(spec.segments, transform: transform)
        if runs.isEmpty { return }

        if spec.action == .fill || spec.action == .fillDraw {
            let poly = buildPolyline(spec.segments, transform: transform)
            if poly.count >= 2 {
                emitFill(poly, into: &commands, bbox: &bbox, clipStack: clipStack)
            }
        }

        for (index, var strokePoly) in runs.enumerated() {
            guard strokePoly.count >= 2 else { continue }
            let isLast = index == runs.count - 1
            if isLast, let tip = spec.arrowEnd {
                let start = strokePoly[strokePoly.count - 2]
                let tipAt = strokePoly[strokePoly.count - 1]
                let pad = spec.shortenCm ?? PictureArrow.tipPadCm(tip)
                let shaft = PictureArrow.shorten(x1: start.x, y1: start.y, x2: tipAt.x, y2: tipAt.y, padCm: pad)
                strokePoly[strokePoly.count - 1] = PointCM(x: shaft.ex, y: shaft.ey)
                commands.append(.arrowHead(
                    at: tipAt,
                    direction: PointCM(x: shaft.ux, y: shaft.uy),
                    kind: tip,
                    lineWidth: lineWidth
                ))
                for p in PictureArrow.headPoints(tip: tipAt, shaft: shaft, kind: tip, sizeCm: pad) {
                    includeInBBox(p, clipStack: clipStack, bbox: &bbox)
                }
            }
            if index == 0, let tip = spec.arrowStart {
                let a = strokePoly[0]
                let b = strokePoly[1]
                let pad = spec.shortenCm ?? PictureArrow.tipPadCm(tip)
                let shaft = PictureArrow.shorten(x1: b.x, y1: b.y, x2: a.x, y2: a.y, padCm: pad)
                strokePoly[0] = PointCM(x: shaft.ex, y: shaft.ey)
                commands.append(.arrowHead(
                    at: a,
                    direction: PointCM(x: -shaft.ux, y: -shaft.uy),
                    kind: tip,
                    lineWidth: lineWidth
                ))
                for p in PictureArrow.headPoints(tip: a, shaft: shaft, kind: tip, sizeCm: pad) {
                    includeInBBox(p, clipStack: clipStack, bbox: &bbox)
                }
            }
            switch spec.action {
            case .draw, .fillDraw:
                emitStrokes(strokePoly, lineWidth: lineWidth, dashed: spec.dashed, clipStack: clipStack, into: &commands, bbox: &bbox)
            case .fill:
                break
            case .clip, .shade, .pattern:
                break
            }
        }
    }

    private static func buildStrokeRuns(_ segments: [PathSegment], transform: Affine2D) -> [[PointCM]] {
        var current: PointCM?
        var poly: [PointCM] = []
        var runs: [[PointCM]] = []

        func flush() {
            if poly.count >= 2 { runs.append(poly) }
            poly = []
        }

        for segment in segments {
            switch segment {
            case .attachedNode:
                continue
            case .move(let coord):
                flush()
                let p = transform.apply(resolve(coord))
                current = p
                poly = [p]
            case .grid(let coord):
                flush()
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                let opp = transform.apply(resolve(coord))
                runs.append(contentsOf: PictureGrid.lines(from: base, to: opp))
                current = base
                poly = []
            case .plot(let spec):
                flush()
                runs.append(PicturePlot.sample(spec, transform: transform))
                current = runs.last?.last
                poly = []
            default:
                let extended = extendPolyline(poly, current: &current, segment: segment, transform: transform)
                poly = extended
            }
        }
        flush()
        return runs
    }

    private static func extendPolyline(
        _ poly: [PointCM],
        current: inout PointCM?,
        segment: PathSegment,
        transform: Affine2D
    ) -> [PointCM] {
        var poly = poly
        switch segment {
        case .move(let coord):
            let p = transform.apply(resolve(coord))
            current = p
            return [p]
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
        case .relativeLinePlus(let coord):
            let base = current ?? PointCM(x: 0, y: 0)
            let d = resolveDelta(coord)
            let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
            if current == nil { poly = [transform.apply(PointCM(x: 0, y: 0))] }
            poly.append(p)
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
                poly.append(PointCM(x: target.x, y: base.y))
                poly.append(target)
            case .verticalFirst:
                poly.append(PointCM(x: base.x, y: target.y))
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
        case .cubicBezier(let c1, let c2, let end):
            let p0 = current ?? PointCM(x: 0, y: 0)
            if current == nil { poly = [p0] }
            let cp1 = transform.apply(resolve(c1))
            let cp2 = transform.apply(resolve(c2))
            let p3 = transform.apply(resolve(end))
            poly.append(contentsOf: PictureBezier.sampleCubic(p0: p0, p1: cp1, p2: cp2, p3: p3))
            current = p3
        case .quadraticBezier(let c1, let end):
            let p0 = current ?? PointCM(x: 0, y: 0)
            if current == nil { poly = [p0] }
            let cp = transform.apply(resolve(c1))
            let p2 = transform.apply(resolve(end))
            poly.append(contentsOf: PictureBezier.sampleQuadratic(p0: p0, p1: cp, p2: p2))
            current = p2
        case .circle(let radius, let unit):
            let center = current ?? PointCM(x: 0, y: 0)
            if current == nil { poly = [center] }
            let r = unit.toCentimeters(radius)
            poly.append(contentsOf: PictureBezier.sampleCircle(center: center, radius: r))
            current = poly.last ?? center
        case .arc(let startDeg, let endDeg, let radius, let unit, let yRadius):
            let startPt = current ?? PointCM(x: 0, y: 0)
            if current == nil { poly = [startPt] }
            let rx = unit.toCentimeters(radius)
            let ry = unit.toCentimeters(yRadius ?? radius)
            poly.append(contentsOf: PictureArc.sample(
                from: startPt,
                startDegrees: startDeg,
                endDegrees: endDeg,
                radiusX: rx,
                radiusY: ry
            ))
            current = poly.last ?? startPt
        case .close:
            if let first = poly.first, poly.count >= 2 {
                poly.append(first)
                current = first
            }
        case .attachedNode:
            break
        case .grid, .plot:
            break
        }
        return poly
    }

    private static func emitNode(
        at placement: PointCM,
        spec: NodeSpec,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        let metrics = PictureNodeMetrics.box(for: spec)
        let center = NodeAnchor.centerFromPlacement(
            placement,
            anchor: spec.anchor,
            width: metrics.width,
            height: metrics.height
        )
        PictureNodeMetrics.includeNodeBBox(at: center, spec: spec, into: &bbox)
        commands.append(.textNode(
            at: center,
            text: spec.text,
            widthCm: metrics.width,
            heightCm: metrics.height,
            align: spec.textAlign
        ))
        if spec.draw {
            let outline = PictureNodeShapes.outline(
                at: center,
                width: metrics.width,
                height: metrics.height,
                shape: spec.shape
            )
            if outline.count >= 2 {
                emitStrokes(outline, lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
            }
        }
    }

    private static func lowerAttachedNodes(
        _ segments: [PathSegment],
        transform: Affine2D,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        var current: PointCM?
        var edgeStart: PointCM?
        var edgeEnd: PointCM?

        func setEdge(from a: PointCM, to b: PointCM) {
            edgeStart = a
            edgeEnd = b
            current = b
        }

        for segment in segments {
            switch segment {
            case .attachedNode(let attached):
                if let a = edgeStart, let b = edgeEnd {
                    let t = attached.pos
                    let center = PointCM(
                        x: a.x + (b.x - a.x) * t,
                        y: a.y + (b.y - a.y) * t
                    )
                    let node = NodeSpec(
                        at: .cartesian(x: center.x, y: center.y, unit: .centimeter),
                        text: attached.text,
                        innerSepCm: attached.innerSepCm,
                        outerSepCm: attached.outerSepCm,
                        minimumSizeCm: attached.minimumSizeCm,
                        textAlign: attached.textAlign,
                        anchor: attached.anchor
                    )
                    emitNode(at: center, spec: node, clipStack: clipStack, into: &commands, bbox: &bbox)
                }
            case .move(let coord):
                current = transform.apply(resolve(coord))
                edgeStart = nil
                edgeEnd = nil
            case .line(let coord):
                let p = transform.apply(resolve(coord))
                if let c = current {
                    setEdge(from: c, to: p)
                } else {
                    current = p
                }
            case .relativeLine(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                let d = resolveDelta(coord)
                let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
                if current != nil {
                    setEdge(from: base, to: p)
                } else {
                    current = p
                }
            case .relativeLinePlus(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                let d = resolveDelta(coord)
                let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
                setEdge(from: base, to: p)
            case .horizontal(let v, let unit):
                let base = current ?? PointCM(x: 0, y: 0)
                let p = PointCM(x: base.x + unit.toCentimeters(v), y: base.y)
                if current != nil {
                    setEdge(from: base, to: p)
                } else {
                    current = p
                }
            case .vertical(let v, let unit):
                let base = current ?? PointCM(x: 0, y: 0)
                let p = PointCM(x: base.x, y: base.y + unit.toCentimeters(v))
                if current != nil {
                    setEdge(from: base, to: p)
                } else {
                    current = p
                }
            case .orthoCorner(let coord, let kind):
                let target = transform.apply(resolve(coord))
                let base = current ?? PointCM(x: 0, y: 0)
                switch kind {
                case .horizontalFirst:
                    let corner = PointCM(x: target.x, y: base.y)
                    if current != nil { setEdge(from: base, to: corner) }
                    setEdge(from: corner, to: target)
                case .verticalFirst:
                    let corner = PointCM(x: base.x, y: target.y)
                    if current != nil { setEdge(from: base, to: corner) }
                    setEdge(from: corner, to: target)
                }
            default:
                var poly: [PointCM] = []
                if let c = current { poly = [c] }
                var cursor = current
                poly = extendPolyline(poly, current: &cursor, segment: segment, transform: transform)
                if poly.count >= 2 {
                    setEdge(from: poly[poly.count - 2], to: poly[poly.count - 1])
                } else if let last = poly.last {
                    current = last
                }
            }
        }
    }

    private static func emitFill(
        _ poly: [PointCM],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        clipStack: [ClipRect]
    ) {
        var fillPoly = poly
        if let first = fillPoly.first, fillPoly.last != first { fillPoly.append(first) }
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            fillPoly = PictureClip.clipPolygon(fillPoly, to: rect)
            guard fillPoly.count >= 3 else { return }
        }
        for p in fillPoly {
            bbox.include(x: p.x, y: p.y)
        }
        commands.append(.fillPath(fillPoly, fillRule: .nonzero))
    }

    private static func emitStrokes(
        _ strokePoly: [PointCM],
        lineWidth: Double,
        dashed: Bool,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        let runs: [[PointCM]]
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            runs = PictureClip.clipPolyline(strokePoly, to: rect)
        } else {
            runs = strokePoly.count >= 2 ? [strokePoly] : []
        }
        for run in runs where run.count >= 2 {
            for p in run {
                bbox.include(x: p.x, y: p.y)
            }
            commands.append(.strokePolyline(run, lineWidth: lineWidth, dashed: dashed))
        }
    }

    private static func includeInBBox(_ p: PointCM, clipStack: [ClipRect], bbox: inout DrawingBBox) {
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            if rect.contains(p) { bbox.include(x: p.x, y: p.y) }
        } else {
            bbox.include(x: p.x, y: p.y)
        }
    }

    private static func buildPolyline(_ segments: [PathSegment], transform: Affine2D) -> [PointCM] {
        var current: PointCM?
        var poly: [PointCM] = []
        for segment in segments {
            switch segment {
            case .grid(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                let opposite = transform.apply(resolve(coord))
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
            case .plot(let spec):
                if poly.isEmpty {
                    poly = PicturePlot.sample(spec, transform: transform)
                    current = poly.last
                }
            default:
                poly = extendPolyline(poly, current: &current, segment: segment, transform: transform)
            }
        }
        return poly
    }

    static func resolve(_ coord: Coordinate) -> PointCM {
        switch coord {
        case .cartesian(let x, let y, let unit):
            return PointCM(x: unit.toCentimeters(x), y: unit.toCentimeters(y))
        case .polar(let angleDegrees, let radius, let radiusUnit):
            let rad = angleDegrees * .pi / 180
            let r = radiusUnit.toCentimeters(radius)
            return PointCM(x: r * cos(rad), y: r * sin(rad))
        case .calcBlend(let from, let to, let fraction):
            let a = resolve(from)
            let b = resolve(to)
            let t = fraction
            return PointCM(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        case .calcProjection(let point, let lineA, let lineB):
            return PictureCalc.project(
                point: resolve(point),
                ontoLineFrom: resolve(lineA),
                to: resolve(lineB)
            )
        case .calcAlongPath(let fraction, let pathSource):
            if let segments = try? PictureParse.parsePathSegmentsSource(pathSource) {
                let pts = buildPolyline(segments, transform: .identity)
                if let p = PictureCalc.pointAlongPolyline(pts, fraction: fraction) { return p }
            }
            return PointCM(x: 0, y: 0)
        }
    }

    static func resolveDelta(_ coord: Coordinate) -> PointCM {
        resolve(coord)
    }
}