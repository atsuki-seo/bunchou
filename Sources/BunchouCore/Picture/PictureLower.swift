import Foundation

public enum PictureLower {
    public static func lower(
        _ picture: PicturePicture,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()
    ) -> DrawingProgram {
        var context = PictureBuildContext()
        var transform = Affine2D.identity
        collectElements(picture.body, context: &context, transform: &transform, foreachEnv: [:])
        var backgroundCommands: [DrawingCommand] = []
        var foregroundCommands: [DrawingCommand] = []
        var bbox = DrawingBBox.empty
        var clipStack: [ClipRect] = []
        transform = .identity
        lowerElements(
            picture.body,
            context: context,
            backgroundInto: &backgroundCommands,
            foregroundInto: &foregroundCommands,
            bbox: &bbox,
            transform: &transform,
            clipStack: &clipStack,
            foreachEnv: [:],
            drawLayer: .main,
            measurer: measurer
        )
        return DrawingProgram(commands: backgroundCommands + foregroundCommands, bbox: bbox)
    }

    private static func collectElements(
        _ elements: [PictureElement],
        context: inout PictureBuildContext,
        transform: inout Affine2D,
        foreachEnv: [String: String]
    ) {
        for element in elements {
            switch element {
            case .declarePattern(let decl):
                context.declaredPatterns[decl.name] = decl.definition
            case .scope(let scope):
                let local = PictureTransformBuilder.affine(for: scope.transforms)
                let saved = transform
                transform = transform.concat(local)
                collectElements(scope.children, context: &context, transform: &transform, foreachEnv: foreachEnv)
                if let bboxName = scope.localBoundingBox {
                    var hull = DrawingBBox.empty
                    collectLocalBBox(scope.children, context: context, transform: transform, into: &hull, foreachEnv: foreachEnv)
                    if !hull.minX.isInfinite {
                        context.registerNodeBox(id: bboxName, box: hull)
                    }
                }
                transform = saved
            case .path(let path):
                collectPath(path, context: &context, transform: transform)
            case .node(let spec):
                collectNode(spec, context: &context, transform: transform)
            case .fitNode(let fit):
                if let hull = context.fitHull(ids: fit.fitIDs, innerSepCm: fit.innerSepCm), let id = fit.id {
                    let cx = (hull.minX + hull.maxX) / 2
                    let cy = (hull.minY + hull.maxY) / 2
                    context.registerCoordinate(name: id, at: PointCM(x: cx, y: cy))
                }
            case .foreach(let loop):
                for row in loop.rows {
                    var env = foreachEnv
                    var expanded = loop.bodySource
                    for (idx, name) in loop.variables.enumerated() where idx < row.count {
                        env[name] = row[idx]
                        expanded = expanded.replacingOccurrences(of: "\\\(name)", with: row[idx])
                    }
                    if let picture = try? PictureParse.parsePictureSource(expanded) {
                        collectElements(picture.body, context: &context, transform: &transform, foreachEnv: env)
                    }
                }
            case .graph(let spec):
                let placed = PictureGraph.layout(spec)
                let byName = Dictionary(uniqueKeysWithValues: placed.map { ($0.name, $0) })
                for p in placed {
                    var node = NodeSpec(
                        at: .cartesian(x: p.center.x, y: p.center.y, unit: .centimeter),
                        text: p.name,
                        innerSepCm: PictureGraph.graphInnerSepCm,
                        draw: spec.nodeStyle.draw,
                        fill: spec.nodeStyle.fill,
                        shape: spec.nodeStyle.shape
                    )
                    node.id = p.name
                    collectNode(node, context: &context, transform: transform)
                }
                for e in spec.edges {
                    guard let a = byName[e.from], let b = byName[e.to] else { continue }
                    let p1 = PictureGraph.borderPoint(on: a, toward: b.center, shape: spec.nodeStyle.shape)
                    let p2 = PictureGraph.borderPoint(on: b, toward: a.center, shape: spec.nodeStyle.shape)
                    let path = PathSpec(
                        action: .draw,
                        segments: [
                            .move(.cartesian(x: p1.x, y: p1.y, unit: .centimeter)),
                            .line(.cartesian(x: p2.x, y: p2.y, unit: .centimeter)),
                        ]
                    )
                    collectPath(path, context: &context, transform: transform)
                }
            case .tree(let spec):
                let (nodes, edges) = PictureTree.layout(spec)
                for n in nodes {
                    let node = NodeSpec(
                        at: .cartesian(x: n.center.x, y: n.center.y, unit: .centimeter),
                        text: n.text,
                        innerSepCm: spec.mindmap ? 0.035 : PictureNodeMetrics.defaultInnerSepCm,
                        minimumSizeCm: spec.mindmap ? max(n.width, n.height) : nil,
                        draw: n.draw,
                        shape: spec.mindmap ? .circle : .rectangle
                    )
                    collectNode(node, context: &context, transform: transform)
                }
                for (a, b) in edges {
                    let path = PathSpec(
                        action: .draw,
                        segments: [
                            .move(.cartesian(x: a.x, y: a.y, unit: .centimeter)),
                            .line(.cartesian(x: b.x, y: b.y, unit: .centimeter)),
                        ]
                    )
                    collectPath(path, context: &context, transform: transform)
                }
            case .declarePattern, .matrix, .anglePic, .spy, .datavis:
                break
            }
        }
    }

    private static func collectLocalBBox(
        _ elements: [PictureElement],
        context: PictureBuildContext,
        transform: Affine2D,
        into hull: inout DrawingBBox,
        foreachEnv: [String: String]
    ) {
        for element in elements {
            switch element {
            case .scope(let scope):
                let local = PictureTransformBuilder.affine(for: scope.transforms)
                collectLocalBBox(scope.children, context: context, transform: transform.concat(local), into: &hull, foreachEnv: foreachEnv)
            case .path(let path):
                let poly = buildPolyline(path.segments, transform: transform, context: context)
                for p in poly { hull.include(x: p.x, y: p.y) }
            case .node(let spec):
                let placement = transform.apply(
                    PictureNodePositioning.resolvePlacement(spec, context: context, resolveCoordinate: resolve)
                )
                PictureNodeMetrics.includeNodeBBox(at: placement, spec: spec, into: &hull)
            case .foreach(let loop):
                for row in loop.rows {
                    var env = foreachEnv
                    var expanded = loop.bodySource
                    for (idx, name) in loop.variables.enumerated() where idx < row.count {
                        env[name] = row[idx]
                        expanded = expanded.replacingOccurrences(of: "\\\(name)", with: row[idx])
                    }
                    if let picture = try? PictureParse.parsePictureSource(expanded) {
                        collectLocalBBox(picture.body, context: context, transform: transform, into: &hull, foreachEnv: env)
                    }
                }
            case .declarePattern, .fitNode, .matrix, .anglePic, .spy, .datavis, .graph, .tree:
                break
            }
        }
    }

    private static func applyingCircleThrough(_ spec: NodeSpec, context: PictureBuildContext) -> NodeSpec {
        guard let through = spec.circleThrough else { return spec }
        var out = spec
        let center = resolve(spec.at, context: context)
        let rim = resolve(through, context: context)
        let radius = hypot(rim.x - center.x, rim.y - center.y)
        out.shape = .circle
        out.innerSepCm = 0
        out.outerSepCm = 0
        out.minimumSizeCm = max(radius * 2, 0.01)
        return out
    }

    private static func collectNode(_ spec: NodeSpec, context: inout PictureBuildContext, transform: Affine2D) {
        let resolved = applyingCircleThrough(spec, context: context)
        let placement = transform.apply(
            PictureNodePositioning.resolvePlacement(resolved, context: context, resolveCoordinate: resolve)
        )
        if let id = resolved.id {
            context.registerCoordinate(name: id, at: placement)
            context.registerNodeBox(id: id, box: PictureNodeMetrics.borderBox(at: placement, spec: resolved))
        }
    }

    private static func collectPath(_ spec: PathSpec, context: inout PictureBuildContext, transform: Affine2D) {
        let poly = buildPolyline(spec.segments, transform: transform, context: context)
        let geom = geometryFromPath(spec.segments, transform: transform, context: context, polyline: poly)
        if let name = spec.namePath, !geom.primitives.isEmpty || poly.count >= 2 {
            context.registerNamedPath(name: name, polyline: poly, geometry: geom)
        }
        if let ix = spec.nameIntersections {
            context.registerIntersections(ix)
        }
    }

    private static func geometryFromPath(
        _ segments: [PathSegment],
        transform: Affine2D,
        context: PictureBuildContext,
        polyline: [PointCM]
    ) -> NamedPathGeometry {
        var movePt: PointCM?
        for seg in segments {
            if case .move(let c) = seg {
                movePt = transform.apply(resolve(c, context: context))
            }
            if case .circle(let radius, let unit) = seg, let center = movePt {
                return NamedPathGeometry(primitives: [
                    .circle(center: center, radius: unit.toCentimeters(radius)),
                ])
            }
        }
        return PictureIntersections.geometryFromPolyline(polyline, explicitCircle: nil)
    }

    private static func lowerElements(
        _ elements: [PictureElement],
        context: PictureBuildContext,
        backgroundInto backgroundCommands: inout [DrawingCommand],
        foregroundInto foregroundCommands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        transform: inout Affine2D,
        clipStack: inout [ClipRect],
        foreachEnv: [String: String],
        drawLayer: PictureDrawLayer,
        measurer: TextMeasuring
    ) {
        for element in elements {
            switch element {
            case .scope(let scope):
                let childLayer = scope.drawLayer == .main ? drawLayer : scope.drawLayer
                let local = PictureTransformBuilder.affine(for: scope.transforms)
                let saved = transform
                transform = transform.concat(local)
                let clipDepth = clipStack.count
                lowerElements(
                    scope.children,
                    context: context,
                    backgroundInto: &backgroundCommands,
                    foregroundInto: &foregroundCommands,
                    bbox: &bbox,
                    transform: &transform,
                    clipStack: &clipStack,
                    foreachEnv: foreachEnv,
                    drawLayer: childLayer,
                    measurer: measurer
                )
                while clipStack.count > clipDepth {
                    clipStack.removeLast()
                    if childLayer == .background {
                        backgroundCommands.append(.popClip)
                    } else {
                        foregroundCommands.append(.popClip)
                    }
                }
                transform = saved
            case .path(let path):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerPath(path, context: context, into: &backgroundCommands, bbox: &ignored, transform: transform, clipStack: &clipStack, measurer: measurer)
                } else {
                    lowerPath(path, context: context, into: &foregroundCommands, bbox: &bbox, transform: transform, clipStack: &clipStack, measurer: measurer)
                }
            case .fitNode(let fit):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerFitNode(fit, context: context, into: &backgroundCommands, bbox: &ignored, clipStack: &clipStack)
                } else {
                    lowerFitNode(fit, context: context, into: &foregroundCommands, bbox: &bbox, clipStack: &clipStack)
                }
            case .foreach(let loop):
                for row in loop.rows {
                    var env = foreachEnv
                    var expanded = loop.bodySource
                    for (idx, name) in loop.variables.enumerated() where idx < row.count {
                        env[name] = row[idx]
                        expanded = expanded.replacingOccurrences(of: "\\\(name)", with: row[idx])
                    }
                    if let picture = try? PictureParse.parsePictureSource(expanded) {
                        lowerElements(
                            picture.body,
                            context: context,
                            backgroundInto: &backgroundCommands,
                            foregroundInto: &foregroundCommands,
                            bbox: &bbox,
                            transform: &transform,
                            clipStack: &clipStack,
                            foreachEnv: env,
                            drawLayer: drawLayer,
                            measurer: measurer
                        )
                    }
                }
            case .node(let spec):
                let resolved = applyingCircleThrough(spec, context: context)
                if resolved.text.isEmpty, !resolved.draw, !resolved.fill {
                    break
                }
                let placement = transform.apply(
                    PictureNodePositioning.resolvePlacement(resolved, context: context, resolveCoordinate: resolve)
                )
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    emitNode(at: placement, spec: resolved, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored, measurer: measurer)
                } else {
                    emitNode(at: placement, spec: resolved, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox, measurer: measurer)
                }
            case .matrix(let matrix):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    PictureMatrix.lower(matrix, transform: transform, into: &backgroundCommands, bbox: &ignored)
                } else {
                    PictureMatrix.lower(matrix, transform: transform, into: &foregroundCommands, bbox: &bbox)
                }
            case .anglePic(let spec):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerAnglePic(spec, context: context, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored)
                } else {
                    lowerAnglePic(spec, context: context, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox)
                }
            case .spy(let spy):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerSpy(spy, context: context, transform: transform, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored)
                } else {
                    lowerSpy(spy, context: context, transform: transform, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox)
                }
            case .datavis(let spec):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerDatavis(spec, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored, measurer: measurer)
                } else {
                    lowerDatavis(spec, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox, measurer: measurer)
                }
            case .graph(let spec):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerGraph(spec, transform: transform, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored, measurer: measurer)
                } else {
                    lowerGraph(spec, transform: transform, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox, measurer: measurer)
                }
            case .tree(let spec):
                if drawLayer == .background {
                    var ignored = DrawingBBox.empty
                    lowerTree(spec, transform: transform, clipStack: clipStack, into: &backgroundCommands, bbox: &ignored, measurer: measurer)
                } else {
                    lowerTree(spec, transform: transform, clipStack: clipStack, into: &foregroundCommands, bbox: &bbox, measurer: measurer)
                }
            case .declarePattern:
                break
            }
        }
    }

    private static func lowerGraph(
        _ spec: GraphSpec,
        transform: Affine2D,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        measurer: TextMeasuring
    ) {
        let placed = PictureGraph.layout(spec, measurer: measurer)
        let byName = Dictionary(uniqueKeysWithValues: placed.map { ($0.name, $0) })
        for p in placed {
            let center = transform.apply(p.center)
            let node = NodeSpec(
                at: .cartesian(x: center.x, y: center.y, unit: .centimeter),
                text: p.name,
                innerSepCm: PictureNodeMetrics.defaultInnerSepCm,
                minimumSizeCm: spec.nodeStyle.shape == .circle ? max(p.width, p.height) : nil,
                draw: spec.nodeStyle.draw,
                fill: spec.nodeStyle.fill,
                shape: spec.nodeStyle.shape
            )
            emitNode(at: center, spec: node, clipStack: clipStack, into: &commands, bbox: &bbox, measurer: measurer)
        }
        for e in spec.edges {
            guard let a = byName[e.from], let b = byName[e.to] else { continue }
            let p1 = transform.apply(PictureGraph.borderPoint(on: a, toward: b.center, shape: spec.nodeStyle.shape))
            let p2 = transform.apply(PictureGraph.borderPoint(on: b, toward: a.center, shape: spec.nodeStyle.shape))
            emitStrokes([p1, p2], lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
            if let label = e.label, !label.isEmpty {
                let dx = p2.x - p1.x
                let dy = p2.y - p1.y
                let len = max(hypot(dx, dy), 1e-6)
                let nx = -dy / len
                let ny = dx / len
                let metrics = LabelMeasure.metrics(for: label, measurer: measurer)
                let offset = abs(nx) * metrics.widthCm / 2 + abs(ny) * metrics.heightCm / 2 + 0.10
                let mid = PointCM(x: (p1.x + p2.x) / 2 + nx * offset, y: (p1.y + p2.y) / 2 + ny * offset)
                let labelSpec = NodeSpec(at: .cartesian(x: mid.x, y: mid.y, unit: .centimeter), text: label)
                emitNode(at: mid, spec: labelSpec, clipStack: clipStack, into: &commands, bbox: &bbox, measurer: measurer)
            }
        }
    }

    private static func lowerTree(
        _ spec: TreeSpec,
        transform: Affine2D,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        measurer: TextMeasuring
    ) {
        let (nodes, edges) = PictureTree.layout(spec)
        for n in nodes {
            let center = transform.apply(n.center)
            let node = NodeSpec(
                at: .cartesian(x: center.x, y: center.y, unit: .centimeter),
                text: n.text,
                innerSepCm: spec.mindmap ? 0.035 : PictureNodeMetrics.defaultInnerSepCm,
                minimumSizeCm: spec.mindmap ? max(n.width, n.height) : nil,
                draw: n.draw,
                shape: spec.mindmap ? .circle : .rectangle
            )
            emitNode(at: center, spec: node, clipStack: clipStack, into: &commands, bbox: &bbox, measurer: measurer)
        }
        for (a, b) in edges {
            let p1 = transform.apply(a)
            let p2 = transform.apply(b)
            emitStrokes([p1, p2], lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
    }

    private static func lowerDatavis(
        _ spec: DatavisSpec,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        measurer: TextMeasuring
    ) {
        let yTickTexts = datavisTickTexts(min: spec.yMin, max: spec.yMax, step: spec.yStep)
        let xTickTexts = datavisTickTexts(min: spec.xMin, max: spec.xMax, step: spec.xStep)
        let yTickW = yTickTexts.map { LabelMeasure.metrics(for: $0, measurer: measurer, innerSepCm: 0.02).widthCm }.max() ?? 0
        let xTickH = xTickTexts.map { LabelMeasure.metrics(for: $0, measurer: measurer, innerSepCm: 0.02).heightCm }.max() ?? 0
        let x0 = max(PictureDatavis.marginLeftCm, yTickW + PictureDatavis.tickLenCm + 0.12)
        let y0 = max(PictureDatavis.marginBottomCm, xTickH + PictureDatavis.tickLenCm + 0.12)
        let plotW = PictureDatavis.plotWidthCm
        let plotH = PictureDatavis.plotHeightCm
        let x1 = x0 + plotW
        let y1 = y0 + plotH

        func mapX(_ v: Double) -> Double {
            guard spec.xMax > spec.xMin else { return x0 }
            return x0 + (v - spec.xMin) / (spec.xMax - spec.xMin) * plotW
        }
        func mapY(_ v: Double) -> Double {
            guard spec.yMax > spec.yMin else { return y0 }
            return y0 + (v - spec.yMin) / (spec.yMax - spec.yMin) * plotH
        }

        emitStrokes([PointCM(x: x0, y: y0), PointCM(x: x1, y: y0)], lineWidth: 0.02, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
        emitStrokes([PointCM(x: x0, y: y0), PointCM(x: x0, y: y1)], lineWidth: 0.02, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)

        var tx = spec.xMin
        while tx <= spec.xMax + 1e-9 {
            let px = mapX(tx)
            emitStrokes(
                [PointCM(x: px, y: y0), PointCM(x: px, y: y0 - PictureDatavis.tickLenCm)],
                lineWidth: 0.02,
                dashed: false,
                clipStack: clipStack,
                into: &commands,
                bbox: &bbox
            )
            tx += spec.xStep
        }
        var ty = spec.yMin
        while ty <= spec.yMax + 1e-9 {
            let py = mapY(ty)
            emitStrokes(
                [PointCM(x: x0 - PictureDatavis.tickLenCm, y: py), PointCM(x: x0, y: py)],
                lineWidth: 0.02,
                dashed: false,
                clipStack: clipStack,
                into: &commands,
                bbox: &bbox
            )
            ty += spec.yStep
        }

        let canvasPoints = spec.points.map { PointCM(x: mapX($0.x), y: mapY($0.y)) }
        let scatter = spec.styles.contains(.scatter)
        let bar = spec.styles.contains(.bar)
        let line = spec.styles.contains(.line) || (spec.styles.isEmpty && !bar)

        if bar {
            let barW = plotW / max(Double(spec.points.count * 2), 2)
            for p in spec.points {
                let bx = min(max(x0, mapX(p.x) - barW / 2), x1 - barW)
                let top = mapY(p.y)
                let rect = [
                    PointCM(x: bx, y: y0),
                    PointCM(x: bx + barW, y: y0),
                    PointCM(x: bx + barW, y: top),
                    PointCM(x: bx, y: top),
                    PointCM(x: bx, y: y0),
                ]
                emitFill(rect, into: &commands, bbox: &bbox, clipStack: clipStack)
            }
        }
        if line, canvasPoints.count >= 2 {
            emitStrokes(canvasPoints, lineWidth: 0.03, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
        if scatter || (!bar && spec.styles.isEmpty) {
            for cp in canvasPoints {
                var circle: [PointCM] = []
                let r = 0.018
                for i in 0...10 {
                    let ang = Double(i) / 10 * 2 * .pi
                    circle.append(PointCM(x: cp.x + cos(ang) * r, y: cp.y + sin(ang) * r))
                }
                emitFill(circle, into: &commands, bbox: &bbox, clipStack: clipStack)
            }
        }

        var txLabel = spec.xMin
        while txLabel <= spec.xMax + 1e-9 {
            let px = mapX(txLabel)
            let text = formatDatavisTick(txLabel)
            let metrics = LabelMeasure.metrics(for: text, measurer: measurer, innerSepCm: 0.02)
            let at = PointCM(x: px, y: y0 - PictureDatavis.tickLenCm - 0.12 - metrics.heightCm / 2)
            let label = NodeSpec(
                at: .cartesian(x: at.x, y: at.y, unit: .centimeter),
                text: text,
                innerSepCm: 0.02
            )
            PictureNodeMetrics.includeNodeBBox(at: at, spec: label, into: &bbox, measurer: measurer)
            commands.append(.textNode(at: at, text: text, widthCm: metrics.widthCm, heightCm: metrics.heightCm, align: .center))
            txLabel += spec.xStep
        }
        var tyLabel = spec.yMin
        while tyLabel <= spec.yMax + 1e-9 {
            let py = mapY(tyLabel)
            let text = formatDatavisTick(tyLabel)
            let metrics = LabelMeasure.metrics(for: text, measurer: measurer, innerSepCm: 0.02)
            let at = PointCM(x: x0 - PictureDatavis.tickLenCm - 0.12 - metrics.widthCm / 2, y: py)
            let label = NodeSpec(
                at: .cartesian(x: at.x, y: at.y, unit: .centimeter),
                text: text,
                innerSepCm: 0.02
            )
            PictureNodeMetrics.includeNodeBBox(at: at, spec: label, into: &bbox, measurer: measurer)
            commands.append(.textNode(at: at, text: text, widthCm: metrics.widthCm, heightCm: metrics.heightCm, align: .center))
            tyLabel += spec.yStep
        }
    }

    private static func datavisTickTexts(min: Double, max: Double, step: Double) -> [String] {
        var texts: [String] = []
        var t = min
        let stride = step == 0 ? 1 : step
        while t <= max + 1e-9 {
            texts.append(formatDatavisTick(t))
            t += stride
        }
        return texts
    }

    private static func formatDatavisTick(_ v: Double) -> String {
        if abs(v - v.rounded()) < 1e-9 { return String(Int(v.rounded())) }
        return String(v)
    }

    private static func lowerSpy(
        _ spec: SpySpec,
        context: PictureBuildContext,
        transform: Affine2D,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        let lensCenter = transform.apply(resolve(spec.lensAt, context: context))
        let radius = spec.sizeCm / 2
        let lensCircle = approximateCircle(center: lensCenter, radius: radius)
        if spec.lensDraw {
            emitStrokes(lensCircle, lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
        let src = transform.apply(resolve(spec.on, context: context))
        let srcHalf = spec.sizeCm / (2 * spec.magnification)
        bbox.include(x: src.x - srcHalf, y: src.y - srcHalf)
        bbox.include(x: src.x + srcHalf, y: src.y + srcHalf)
    }

    private static func approximateCircle(center: PointCM, radius: Double) -> [PointCM] {
        let n = 32
        return (0..<n).map { k in
            let t = Double(k) / Double(n) * 2 * Double.pi
            return PointCM(x: center.x + radius * cos(t), y: center.y + radius * sin(t))
        }
    }

    private static func lowerAnglePic(
        _ spec: AnglePicSpec,
        context: PictureBuildContext,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        guard spec.draw else { return }
        guard let legA = context.namedCoords[spec.legStart],
              let vertex = context.namedCoords[spec.vertex],
              let legC = context.namedCoords[spec.legEnd] else { return }
        let arc = PictureAngles.angleArcPoints(
            vertex: vertex,
            towardA: legA,
            towardC: legC,
            radiusCm: spec.radiusCm
        )
        guard arc.count >= 2 else { return }
        emitStrokes(arc, lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
    }

    private static func lowerFitNode(
        _ fit: FitNodeSpec,
        context: PictureBuildContext,
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        clipStack: inout [ClipRect]
    ) {
        guard let hull = context.fitHull(ids: fit.fitIDs, innerSepCm: fit.innerSepCm), !hull.minX.isInfinite else { return }
        let rect = [
            PointCM(x: hull.minX, y: hull.minY),
            PointCM(x: hull.maxX, y: hull.minY),
            PointCM(x: hull.maxX, y: hull.maxY),
            PointCM(x: hull.minX, y: hull.maxY),
            PointCM(x: hull.minX, y: hull.minY),
        ]
        if fit.fill {
            emitFill(rect, into: &commands, bbox: &bbox, clipStack: clipStack)
        }
        if fit.draw {
            emitStrokes(rect, lineWidth: 0.04, dashed: false, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
        for p in rect {
            bbox.include(x: p.x, y: p.y)
        }
    }

    private static func lowerPath(
        _ spec: PathSpec,
        context: PictureBuildContext,
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        transform: Affine2D,
        clipStack: inout [ClipRect],
        measurer: TextMeasuring
    ) {
        lowerAttachedNodes(
            spec.segments,
            context: context,
            transform: transform,
            clipStack: clipStack,
            into: &commands,
            bbox: &bbox,
            measurer: measurer
        )

        if spec.action == .pathOnly {
            let poly = buildPolyline(spec.segments, transform: transform, context: context)
            includePathConstructionBBox(spec.segments, transform: transform, context: context, poly: poly, clipStack: clipStack, bbox: &bbox)
            return
        }

        if spec.action == .clip {
            let poly = buildPolyline(spec.segments, transform: transform, context: context)
            guard poly.count >= 2 else { return }
            var closed = poly
            if let first = closed.first, closed.last != first { closed.append(first) }
            includePathConstructionBBox(spec.segments, transform: transform, context: context, poly: closed, clipStack: clipStack, bbox: &bbox)
            if let rect = ClipRect.fromPoints(closed) {
                clipStack.append(rect)
            }
            commands.append(.pushClip(closed))
            return
        }

        let lineWidth = 0.04
        let runs = buildStrokeRuns(spec.segments, transform: transform, context: context)

        let poly = buildPolyline(spec.segments, transform: transform, context: context)
        includePathConstructionBBox(spec.segments, transform: transform, context: context, poly: poly, clipStack: clipStack, bbox: &bbox)
        if spec.action == .fill || spec.action == .fillDraw {
            if poly.count >= 2 {
                if let fading = spec.pathFading {
                    let base = spec.fillColor ?? RGBColor(r: 0, g: 0, b: 0)
                    emitFadeFill(poly, color: base, fading: fading, clipStack: clipStack, into: &commands, bbox: &bbox)
                } else {
                    emitFill(poly, into: &commands, bbox: &bbox, clipStack: clipStack)
                }
            }
        }
        if spec.action == .shade || spec.action == .shadeDraw, let shade = spec.shade, poly.count >= 2 {
            emitShade(poly, kind: shadePaintKind(shade), clipStack: clipStack, into: &commands, bbox: &bbox)
        }
        if spec.action == .pattern, let pattern = spec.pattern, poly.count >= 2 {
            emitPattern(poly, spec: pattern, context: context, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
        if runs.isEmpty, spec.action != .shade, spec.action != .shadeDraw, spec.action != .pattern { return }

        for (index, var strokePoly) in runs.enumerated() {
            guard strokePoly.count >= 2 else { continue }
            if spec.applyDecoration, let deco = spec.decoration {
                let morphed = PictureDecorations.morph(strokePoly, kind: deco)
                if morphed.count >= 2 {
                    emitPathStrokes(
                        morphed,
                        spec: spec,
                        lineWidth: lineWidth,
                        clipStack: clipStack,
                        into: &commands,
                        bbox: &bbox
                    )
                }
                continue
            }
            let isLast = index == runs.count - 1
            if isLast, let tip = spec.arrowEnd {
                let start = strokePoly[strokePoly.count - 2]
                let tipAt = strokePoly[strokePoly.count - 1]
                let scale = spec.arrowEndScale ?? 1.0
                let pad = (spec.shortenCm ?? PictureArrow.tipPadCm(tip)) * scale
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
                let scale = spec.arrowStartScale ?? 1.0
                let pad = (spec.shortenCm ?? PictureArrow.tipPadCm(tip)) * scale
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
                emitPathStrokes(
                    strokePoly,
                    spec: spec,
                    lineWidth: lineWidth,
                    clipStack: clipStack,
                    into: &commands,
                    bbox: &bbox
                )
            case .fill:
                break
            case .shadeDraw:
                emitPathStrokes(
                    strokePoly,
                    spec: spec,
                    lineWidth: lineWidth,
                    clipStack: clipStack,
                    into: &commands,
                    bbox: &bbox
                )
            case .pathOnly, .clip, .shade, .pattern:
                break
            }
        }
    }

    private static func shadePaintKind(_ spec: ShadeSpec) -> ShadePaintKind {
        switch spec.kind {
        case .axialVertical(let top, let bottom):
            return .axialVertical(top: top, bottom: bottom)
        case .axialHorizontal(let left, let right):
            return .axialHorizontal(left: left, right: right)
        case .radial(let inner, let outer):
            return .radial(inner: inner, outer: outer)
        case .catalog(let name):
            if let k = PictureShadingCatalog.resolve(name) {
                return shadePaintKind(ShadeSpec(kind: k))
            }
            return .axialVertical(top: RGBColor(r: 0, g: 0, b: 0), bottom: RGBColor(r: 1, g: 1, b: 1))
        }
    }

    private static func emitShade(
        _ poly: [PointCM],
        kind: ShadePaintKind,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        var fillPoly = poly
        if let first = fillPoly.first, fillPoly.last != first { fillPoly.append(first) }
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            fillPoly = PictureClip.clipPolygon(fillPoly, to: rect)
            guard fillPoly.count >= 3 else { return }
        }
        for p in fillPoly { bbox.include(x: p.x, y: p.y) }
        commands.append(.shadePath(fillPoly, shade: kind))
    }

    private static func emitFadeFill(
        _ poly: [PointCM],
        color: RGBColor,
        fading: BuiltinFading,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        var fillPoly = poly
        if let first = fillPoly.first, fillPoly.last != first { fillPoly.append(first) }
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            fillPoly = PictureClip.clipPolygon(fillPoly, to: rect)
            guard fillPoly.count >= 3 else { return }
        }
        for p in fillPoly { bbox.include(x: p.x, y: p.y) }
        commands.append(.fadeFill(fillPoly, color: color, fading: fading))
    }

    private static func emitPattern(
        _ poly: [PointCM],
        spec: PatternSpec,
        context: PictureBuildContext,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        var fillPoly = poly
        if let first = fillPoly.first, fillPoly.last != first { fillPoly.append(first) }
        if let rect = PictureClip.effectiveRect(stack: clipStack) {
            fillPoly = PictureClip.clipPolygon(fillPoly, to: rect)
            guard fillPoly.count >= 3 else { return }
        }
        for p in fillPoly { bbox.include(x: p.x, y: p.y) }
        let tile = spec.resolveTile(declared: context.declaredPatterns)
        commands.append(.patternFill(fillPoly, tile: tile, color: spec.color))
    }

    private static func plotPolylinePoints(_ spec: PlotSpec, transform: Affine2D) -> [PointCM] {
        do {
            return try PicturePlot.points(for: spec, transform: transform)
        } catch {
            FileHandle.standardError.write(Data("plot data missing: \(error)\n".utf8))
            return []
        }
    }

    private static func buildStrokeRuns(
        _ segments: [PathSegment],
        transform: Affine2D,
        context: PictureBuildContext
    ) -> [[PointCM]] {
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
                let p = transform.apply(resolve(coord, context: context))
                current = p
                poly = [p]
            case .grid(let coord):
                flush()
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                let opp = transform.apply(resolve(coord, context: context))
                runs.append(contentsOf: PictureGrid.lines(from: base, to: opp))
                current = base
                poly = []
            case .plot(let spec):
                flush()
                runs.append(plotPolylinePoints(spec, transform: transform))
                current = runs.last?.last
                poly = []
            default:
                let extended = extendPolyline(
                    poly,
                    current: &current,
                    segment: segment,
                    transform: transform,
                    context: context
                )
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
        transform: Affine2D,
        context: PictureBuildContext
    ) -> [PointCM] {
        var poly = poly
        switch segment {
        case .move(let coord):
            let p = transform.apply(resolve(coord, context: context))
            current = p
            return [p]
        case .line(let coord):
            let p = transform.apply(resolve(coord, context: context))
            if current == nil { current = p; poly = [p] }
            poly.append(p)
            current = p
        case .relativeLine(let coord):
            let base = current ?? PointCM(x: 0, y: 0)
            let d = resolveDelta(coord, context: context)
            let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
            if current == nil { poly = [transform.apply(PointCM(x: 0, y: 0))] }
            poly.append(p)
            current = p
        case .relativeLinePlus(let coord):
            let base = current ?? PointCM(x: 0, y: 0)
            let d = resolveDelta(coord, context: context)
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
            let target = transform.apply(resolve(coord, context: context))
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
            let opposite = transform.apply(resolve(coord, context: context))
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
            let cp1 = transform.apply(resolve(c1, context: context))
            let cp2 = transform.apply(resolve(c2, context: context))
            let p3 = transform.apply(resolve(end, context: context))
            poly.append(contentsOf: PictureBezier.sampleCubic(p0: p0, p1: cp1, p2: cp2, p3: p3))
            current = p3
        case .quadraticBezier(let c1, let end):
            let p0 = current ?? PointCM(x: 0, y: 0)
            if current == nil { poly = [p0] }
            let cp = transform.apply(resolve(c1, context: context))
            let p2 = transform.apply(resolve(end, context: context))
            poly.append(contentsOf: PictureBezier.sampleQuadratic(p0: p0, p1: cp, p2: p2))
            current = p2
        case .parabola(let end):
            let p0 = current ?? transform.apply(PointCM(x: 0, y: 0))
            if current == nil { poly = [p0] }
            let p2 = transform.apply(resolve(end, context: context))
            let ctrl = PictureParabola.defaultControl(start: p0, end: p2)
            poly.append(contentsOf: PictureBezier.sampleQuadratic(p0: p0, p1: ctrl, p2: p2))
            current = p2
        case .parabolaBend(let bend, let end):
            let p0 = current ?? transform.apply(PointCM(x: 0, y: 0))
            if current == nil { poly = [p0] }
            let cp = transform.apply(resolve(bend, context: context))
            let p2 = transform.apply(resolve(end, context: context))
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
        bbox: inout DrawingBBox,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()
    ) {
        let metrics = PictureNodeMetrics.box(for: spec, measurer: measurer)
        let center = NodeAnchor.centerFromPlacement(
            placement,
            anchor: spec.placementAnchor,
            width: metrics.width,
            height: metrics.height
        )
        PictureNodeMetrics.includeNodeBBox(at: center, spec: spec, into: &bbox, measurer: measurer)
        if spec.dropShadow {
            let offset = PointCM(x: 0.2, y: -0.2)
            let shadowCenter = PointCM(x: center.x + offset.x, y: center.y + offset.y)
            let shadowOutline = PictureNodeShapes.outline(
                at: shadowCenter,
                width: metrics.width,
                height: metrics.height,
                shape: spec.shape
            )
            if shadowOutline.count >= 3 {
                emitFill(shadowOutline, into: &commands, bbox: &bbox, clipStack: clipStack)
            }
        }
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
        context: PictureBuildContext,
        transform: Affine2D,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox,
        measurer: TextMeasuring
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
                    var placement = PointCM(
                        x: a.x + (b.x - a.x) * t,
                        y: a.y + (b.y - a.y) * t
                    )
                    if attached.perpOffsetCm != 0 {
                        let dx = b.x - a.x
                        let dy = b.y - a.y
                        let len = hypot(dx, dy)
                        if len > 1e-9 {
                            let nx = -dy / len
                            let ny = dx / len
                            placement.x += nx * attached.perpOffsetCm
                            placement.y += ny * attached.perpOffsetCm
                        }
                    }
                    let node = NodeSpec(
                        at: .cartesian(x: placement.x, y: placement.y, unit: .centimeter),
                        text: attached.text,
                        innerSepCm: attached.innerSepCm,
                        outerSepCm: attached.outerSepCm,
                        minimumSizeCm: attached.minimumSizeCm,
                        textAlign: attached.textAlign,
                        anchor: attached.anchor
                    )
                    emitNode(at: placement, spec: node, clipStack: clipStack, into: &commands, bbox: &bbox, measurer: measurer)
                }
            case .move(let coord):
                current = transform.apply(resolve(coord, context: context))
                edgeStart = nil
                edgeEnd = nil
            case .line(let coord):
                let p = transform.apply(resolve(coord, context: context))
                if let c = current {
                    setEdge(from: c, to: p)
                } else {
                    current = p
                }
            case .relativeLine(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                let d = resolveDelta(coord, context: context)
                let p = transform.apply(PointCM(x: base.x + d.x, y: base.y + d.y))
                if current != nil {
                    setEdge(from: base, to: p)
                } else {
                    current = p
                }
            case .relativeLinePlus(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                let d = resolveDelta(coord, context: context)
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
                let target = transform.apply(resolve(coord, context: context))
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
                poly = extendPolyline(poly, current: &cursor, segment: segment, transform: transform, context: context)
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

    private static func emitPathStrokes(
        _ strokePoly: [PointCM],
        spec: PathSpec,
        lineWidth: Double,
        clipStack: [ClipRect],
        into commands: inout [DrawingCommand],
        bbox: inout DrawingBBox
    ) {
        if spec.doublePath {
            let dist = spec.doubleDistanceCm ?? PicturePathDouble.defaultDistanceCm
            for offsetPoly in PicturePathDouble.offsetPolylines(strokePoly, distanceCm: dist) {
                emitStrokes(offsetPoly, lineWidth: lineWidth, dashed: spec.dashed, clipStack: clipStack, into: &commands, bbox: &bbox)
            }
        } else {
            emitStrokes(strokePoly, lineWidth: lineWidth, dashed: spec.dashed, clipStack: clipStack, into: &commands, bbox: &bbox)
        }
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
        let pad = lineWidth / 2
        for run in runs where run.count >= 2 {
            for p in run {
                bbox.include(x: p.x - pad, y: p.y - pad)
                bbox.include(x: p.x + pad, y: p.y + pad)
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

    private static func buildPolyline(
        _ segments: [PathSegment],
        transform: Affine2D,
        context: PictureBuildContext
    ) -> [PointCM] {
        var current: PointCM?
        var poly: [PointCM] = []
        for segment in segments {
            switch segment {
            case .grid(let coord):
                let base = current ?? PointCM(x: 0, y: 0)
                if current == nil { poly = [base] }
                let opposite = transform.apply(resolve(coord, context: context))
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
                    poly = plotPolylinePoints(spec, transform: transform)
                    current = poly.last
                }
            default:
                poly = extendPolyline(poly, current: &current, segment: segment, transform: transform, context: context)
            }
        }
        return poly
    }

    private static func includePathConstructionBBox(
        _ segments: [PathSegment],
        transform: Affine2D,
        context: PictureBuildContext,
        poly: [PointCM],
        clipStack: [ClipRect],
        bbox: inout DrawingBBox
    ) {
        for p in poly {
            includeInBBox(p, clipStack: clipStack, bbox: &bbox)
        }
        var current: PointCM?
        for segment in segments {
            switch segment {
            case .move(let coord):
                current = transform.apply(resolve(coord, context: context))
            case .cubicBezier(let c1, let c2, let end):
                includeInBBox(transform.apply(resolve(c1, context: context)), clipStack: clipStack, bbox: &bbox)
                includeInBBox(transform.apply(resolve(c2, context: context)), clipStack: clipStack, bbox: &bbox)
                current = transform.apply(resolve(end, context: context))
            case .quadraticBezier(let c1, let end):
                includeInBBox(transform.apply(resolve(c1, context: context)), clipStack: clipStack, bbox: &bbox)
                current = transform.apply(resolve(end, context: context))
            case .line(let coord), .rectangle(let coord):
                current = transform.apply(resolve(coord, context: context))
            default:
                break
            }
            _ = current
        }
    }

    static func resolve(_ coord: Coordinate, context: PictureBuildContext = PictureBuildContext()) -> PointCM {
        switch coord {
        case .cartesian(let x, let y, let unit):
            return PointCM(x: unit.toCentimeters(x), y: unit.toCentimeters(y))
        case .polar(let angleDegrees, let radius, let radiusUnit):
            let rad = angleDegrees * .pi / 180
            let r = radiusUnit.toCentimeters(radius)
            return PointCM(x: r * cos(rad), y: r * sin(rad))
        case .named(let name):
            return context.namedCoords[name] ?? PointCM(x: 0, y: 0)
        case .barycentric(let weights):
            let total = weights.values.reduce(0, +)
            guard total > 0 else { return PointCM(x: 0, y: 0) }
            var sx = 0.0
            var sy = 0.0
            for (name, w) in weights {
                let p = context.namedCoords[name] ?? PointCM(x: 0, y: 0)
                sx += p.x * w
                sy += p.y * w
            }
            return PointCM(x: sx / total, y: sy / total)
        case .canvas(let x, let y, let xUnit, let yUnit):
            return PointCM(x: xUnit.toCentimeters(x), y: yUnit.toCentimeters(y))
        case .threeD(let x, let y, let z, let unit):
            return PictureCalc.oblique3D(
                x: unit.toCentimeters(x),
                y: unit.toCentimeters(y),
                z: unit.toCentimeters(z)
            )
        case .calcBlend(let from, let to, let fraction):
            let a = resolve(from, context: context)
            let b = resolve(to, context: context)
            let t = fraction
            return PointCM(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        case .calcProjection(let point, let lineA, let lineB):
            return PictureCalc.project(
                point: resolve(point, context: context),
                ontoLineFrom: resolve(lineA, context: context),
                to: resolve(lineB, context: context)
            )
        case .calcAlongPath(let fraction, let pathSource):
            if let segments = try? PictureParse.parsePathSegmentsSource(pathSource) {
                let pts = buildPolyline(segments, transform: .identity, context: context)
                if let p = PictureCalc.pointAlongPolyline(pts, fraction: fraction) { return p }
            }
            return PointCM(x: 0, y: 0)
        }
    }

    static func resolveDelta(_ coord: Coordinate, context: PictureBuildContext = PictureBuildContext()) -> PointCM {
        resolve(coord, context: context)
    }
}