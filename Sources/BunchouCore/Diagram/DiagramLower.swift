import Foundation

enum DiagramLower {
    static func picture(from layout: DiagramLayoutResult) -> PicturePicture {
        var body: [PictureElement] = []
        let parents = Set(layout.nodes.compactMap(\.node.parentId))
        for item in layout.nodes {
            body.append(contentsOf: paintNode(item, packageHasMembers: parents.contains(item.node.id)))
        }
        for guide in layout.guides {
            body.append(contentsOf: paintGuide(guide))
        }
        for edge in layout.edges {
            body.append(contentsOf: paintEdge(edge, kind: layout.kind, nodes: layout.nodes))
        }
        return PicturePicture(unit: .centimeter, body: body)
    }

    private static func paintNode(_ item: PlacedDiagramNode, packageHasMembers: Bool) -> [PictureElement] {
        let box = item.box
        let node = item.node
        var out: [PictureElement] = []
        switch node.shape {
        case .initial:
            out.append(circle(box: box, fill: true))
        case .finalState:
            out.append(circle(box: box, fill: false))
            let inset = DrawingBBox(
                minX: box.minX + 0.06,
                minY: box.minY + 0.06,
                maxX: box.maxX - 0.06,
                maxY: box.maxY - 0.06
            )
            out.append(circle(box: inset, fill: true))
        case .bar:
            out.append(rect(box: box, fill: true))
        case .actor:
            out.append(contentsOf: actorFigure(box: box, label: node.label))
        case .ellipse:
            let cx = (box.minX + box.maxX) / 2
            let ellipseH = item.labelSeat == .below
                ? box.height - (LabelMeasure.metrics(for: node.label).heightCm + 0.12)
                : box.height
            let cy = box.minY + ellipseH / 2
            out.append(.node(NodeSpec(
                at: .cartesian(x: cx, y: cy, unit: .centimeter),
                text: "",
                innerSepCm: 0.12,
                fixedWidthCm: box.width,
                fixedHeightCm: ellipseH,
                draw: true,
                shape: .ellipse
            )))
            if item.labelSeat == .below {
                let labelY = box.minY - LabelMeasure.metrics(for: node.label).heightCm / 2 - 0.06
                out.append(labelNode(text: node.label, x: cx, y: labelY, align: .center))
            } else {
                out.append(labelNode(text: node.label, x: cx, y: cy, align: .center))
            }
        case .diamond:
            let cx = (box.minX + box.maxX) / 2
            let cy = (box.minY + box.maxY) / 2
            out.append(.node(NodeSpec(
                at: .cartesian(x: cx, y: cy, unit: .centimeter),
                text: "",
                innerSepCm: 0.1,
                fixedWidthCm: box.width,
                fixedHeightCm: box.height,
                draw: true,
                shape: .diamond
            )))
            out.append(labelNode(text: node.label, x: cx, y: cy, align: .center))
        case .package:
            let nameM = LabelMeasure.metrics(for: node.label)
            let stereo = node.stereotype.flatMap { $0.isEmpty ? nil : "«\($0)»" }
            let stereoW = stereo.map { LabelMeasure.metrics(for: $0).widthCm } ?? 0
            let tabNeed = max(nameM.widthCm, stereoW) + 0.16
            let tabW = packageHasMembers ? max(min(1.1, box.width * 0.4), tabNeed) : min(1.1, box.width * 0.4)
            let tabH = LabelMeasure.packageTabHeightCm(name: nameM)
            let tab = DrawingBBox(minX: box.minX, minY: box.maxY, maxX: box.minX + tabW, maxY: box.maxY + tabH)
            out.append(rect(box: tab, fill: false))
            out.append(rect(box: box, fill: false))
            if packageHasMembers {
                out.append(labelNode(text: node.label, x: tab.minX + 0.08 + nameM.widthCm / 2, y: (tab.minY + tab.maxY) / 2, align: .center))
                if let stereo {
                    out.append(labelNode(text: stereo, x: (box.minX + box.maxX) / 2, y: box.maxY - 0.18, align: .center))
                }
            } else if let stereo {
                out.append(labelNode(text: stereo, x: (box.minX + box.maxX) / 2, y: box.maxY - 0.18, align: .center))
                out.append(labelNode(text: node.label, x: (box.minX + box.maxX) / 2, y: box.maxY - 0.46, align: .center))
            } else {
                out.append(labelNode(
                    text: node.label,
                    x: (box.minX + box.maxX) / 2,
                    y: box.maxY - 0.22,
                    align: .center
                ))
            }
        case .component:
            out.append(rect(box: box, fill: false))
            let tabW = 0.28
            let tabH = 0.16
            out.append(rect(box: DrawingBBox(minX: box.minX - 0.08, minY: box.maxY - 0.38, maxX: box.minX + tabW, maxY: box.maxY - 0.38 + tabH), fill: false))
            out.append(rect(box: DrawingBBox(minX: box.minX - 0.08, minY: box.minY + 0.22, maxX: box.minX + tabW, maxY: box.minY + 0.22 + tabH), fill: false))
            out.append(contentsOf: compartmentLabels(node: node, box: box, leftInset: 0.36))
        case .node3d:
            let dx = 0.22
            let dy = 0.22
            out.append(.path(PathSpec(action: .draw, segments: [
                .move(pt(box.maxX, box.minY)),
                .line(pt(box.maxX + dx, box.minY + dy)),
                .line(pt(box.maxX + dx, box.maxY + dy)),
                .line(pt(box.minX + dx, box.maxY + dy)),
                .line(pt(box.minX, box.maxY)),
            ])))
            out.append(.path(PathSpec(action: .draw, segments: [
                .move(pt(box.maxX, box.maxY)),
                .line(pt(box.maxX + dx, box.maxY + dy)),
            ])))
            out.append(rect(box: box, fill: false))
            out.append(contentsOf: compartmentLabels(node: node, box: box))
        case .note:
            out.append(rect(box: box, fill: false))
            out.append(contentsOf: compartmentLabels(node: node, box: box))
        case .rounded:
            out.append(roundedRect(box: box))
            out.append(contentsOf: compartmentLabels(node: node, box: box))
        case .port:
            out.append(rect(box: box, fill: false))
            let portName = LabelMeasure.metrics(for: node.label)
            out.append(labelNode(
                text: node.label,
                x: box.maxX + 0.10 + portName.widthCm / 2,
                y: (box.minY + box.maxY) / 2,
                align: .center
            ))
        case .provided:
            out.append(circle(box: box, fill: false))
            let providedName = LabelMeasure.metrics(for: node.label)
            out.append(labelNode(
                text: node.label,
                x: (box.minX + box.maxX) / 2,
                y: box.minY - 0.10 - providedName.heightCm / 2,
                align: .center
            ))
        case .required:
            out.append(socket(box: box))
            let requiredName = LabelMeasure.metrics(for: node.label)
            out.append(labelNode(
                text: node.label,
                x: (box.minX + box.maxX) / 2,
                y: box.minY - 0.10 - requiredName.heightCm / 2,
                align: .center
            ))
        case .frame, .rectangle, .circle:
            out.append(rect(box: box, fill: false))
            out.append(contentsOf: compartmentLabels(node: node, box: box))
        }
        return out
    }

    private static func compartmentLabels(node: DiagramNode, box: DrawingBBox, leftInset: Double = 0) -> [PictureElement] {
        var lines: [(String, NodeTextAlign, Bool)] = []
        if let stereotype = node.stereotype, !stereotype.isEmpty {
            lines.append(("«\(stereotype)»", .center, false))
        }
        if node.isAbstract {
            lines.append(("{abstract}", .center, false))
        }
        lines.append((node.label, .center, node.underline))
        for compartment in node.compartments {
            for line in compartment.lines {
                lines.append((line, .left, false))
            }
        }
        var y = box.maxY - DiagramLayout.padY - DiagramLayout.lineH / 2
        var out: [PictureElement] = []
        for (text, align, underline) in lines where !text.isEmpty {
            let lineM = LabelMeasure.metrics(for: text)
            let x = align == .left
                ? box.minX + leftInset + DiagramLayout.padX + lineM.widthCm / 2
                : (box.minX + leftInset + box.maxX) / 2
            out.append(labelNode(text: text, x: x, y: y, align: align))
            if underline {
                let m = LabelMeasure.metrics(for: text)
                let half = m.widthCm / 2
                out.append(.path(PathSpec(action: .draw, segments: [
                    .move(pt(x - half, y - 0.12)),
                    .line(pt(x + half, y - 0.12)),
                ])))
            }
            y -= DiagramLayout.lineH
        }
        return out
    }

    private static func paintGuide(_ guide: DiagramGuide) -> [PictureElement] {
        var out: [PictureElement] = []
        if guide.points.count >= 2 {
            var segments: [PathSegment] = [.move(pt(guide.points[0].x, guide.points[0].y))]
            for p in guide.points.dropFirst() {
                segments.append(.line(pt(p.x, p.y)))
            }
            out.append(.path(PathSpec(action: .draw, segments: segments, dashed: guide.dashed)))
        }
        if guide.kind == .frame || guide.kind == .axis, let label = guide.label, let first = guide.points.first {
            let m = LabelMeasure.metrics(for: label)
            if guide.kind == .axis {
                out.append(labelNode(text: label, x: first.x + m.widthCm / 2, y: first.y - m.heightCm / 2 - 0.10, align: .center))
            } else {
                out.append(labelNode(
                    text: label,
                    x: first.x + 0.12 + m.widthCm / 2,
                    y: first.y - 0.10 - m.heightCm / 2,
                    align: .center
                ))
            }
        }
        return out
    }

    private static func paintEdge(_ edge: PlacedDiagramEdge, kind: DiagramKind, nodes: [PlacedDiagramNode]) -> [PictureElement] {
        guard edge.points.count >= 2 else { return [] }
        var segments: [PathSegment] = [.move(pt(edge.points[0].x, edge.points[0].y))]
        for p in edge.points.dropFirst() {
            segments.append(.line(pt(p.x, p.y)))
        }
        let dashed = edge.edge.dashed
            || edge.edge.relation == .dependency
            || edge.edge.relation == .realization
            || edge.edge.relation == .returnMessage
            || edge.edge.relation == .include
            || edge.edge.relation == .extend
        var out: [PictureElement] = [
            .path(PathSpec(
                action: .draw,
                segments: segments,
                dashed: dashed
            )),
        ]
        let end = edge.points[edge.points.count - 1]
        let prev = edge.points[edge.points.count - 2]
        switch edge.edge.relation {
        case .association, .aggregation, .composition:
            break
        case .generalization, .realization:
            let filled = (edge.edge.label ?? "").lowercased().contains("extension")
            out.append(triangleMark(at: end, from: prev, filled: filled))
        case .message where kind == .sequenceDiagram && !edge.edge.async && !edge.edge.dashed:
            out.append(triangleMark(at: end, from: prev, filled: true))
        default:
            out.append(openArrowMark(at: end, from: prev))
        }
        if edge.edge.relation == .composition || edge.edge.relation == .aggregation {
            let tip = edge.points[0]
            let next = edge.points[1]
            out.append(diamondMark(at: tip, toward: next, filled: edge.edge.relation == .composition))
        }
        if let label = edge.edge.label, !label.isEmpty, edge.points.count >= 2 {
            let p = nearEdgeLabelPoint(edge.points[0], edge.points[edge.points.count - 1], text: label, nodes: nodes, kind: kind)
            out.append(labelNode(text: label, x: p.x, y: p.y, align: .center))
        }
        if let mul = edge.edge.fromMultiplicity, edge.points.count >= 2 {
            let p = endpointLabelPoint(edge.points[0], edge.points[1], text: mul, nodes: nodes, kind: kind)
            out.append(labelNode(text: mul, x: p.x, y: p.y, align: .center))
        }
        if let mul = edge.edge.toMultiplicity, edge.points.count >= 2 {
            let last = edge.points.count - 1
            let p = endpointLabelPoint(edge.points[last], edge.points[last - 1], text: mul, nodes: nodes, kind: kind)
            out.append(labelNode(text: mul, x: p.x, y: p.y, align: .center))
        }
        return out
    }

    private static func actorFigure(box: DrawingBBox, label: String) -> [PictureElement] {
        let cx = (box.minX + box.maxX) / 2
        let iconTop = box.maxY
        let hipY = iconTop - 0.95
        let feetY = iconTop - LabelMeasure.actorIconHeightCm
        let name = LabelMeasure.metrics(for: label)
        let head = DrawingBBox(minX: cx - 0.16, minY: iconTop - 0.42, maxX: cx + 0.16, maxY: iconTop - 0.10)
        return [
            circle(box: head, fill: false),
            .path(PathSpec(action: .draw, segments: [
                .move(pt(cx, head.minY)),
                .line(pt(cx, hipY)),
            ])),
            .path(PathSpec(action: .draw, segments: [
                .move(pt(cx - 0.28, iconTop - 0.7)),
                .line(pt(cx + 0.28, iconTop - 0.7)),
            ])),
            .path(PathSpec(action: .draw, segments: [
                .move(pt(cx, hipY)),
                .line(pt(cx - 0.22, feetY)),
            ])),
            .path(PathSpec(action: .draw, segments: [
                .move(pt(cx, hipY)),
                .line(pt(cx + 0.22, feetY)),
            ])),
            labelNode(text: label, x: cx, y: box.minY + name.heightCm / 2, align: .center),
        ]
    }

    private static func triangleMark(at tip: PointCM, from: PointCM, filled: Bool) -> PictureElement {
        let dx = tip.x - from.x
        let dy = tip.y - from.y
        let len = max(hypot(dx, dy), 1e-6)
        let ux = dx / len
        let uy = dy / len
        let px = -uy
        let py = ux
        let base = PointCM(x: tip.x - ux * 0.28, y: tip.y - uy * 0.28)
        let left = PointCM(x: base.x + px * 0.12, y: base.y + py * 0.12)
        let right = PointCM(x: base.x - px * 0.12, y: base.y - py * 0.12)
        return .path(PathSpec(
            action: filled ? .fillDraw : .draw,
            segments: [
                .move(pt(tip.x, tip.y)),
                .line(pt(left.x, left.y)),
                .line(pt(right.x, right.y)),
                .close,
            ]
        ))
    }

    private static func openArrowMark(at tip: PointCM, from: PointCM) -> PictureElement {
        let dx = tip.x - from.x
        let dy = tip.y - from.y
        let len = max(hypot(dx, dy), 1e-6)
        let ux = dx / len
        let uy = dy / len
        let px = -uy
        let py = ux
        let left = PointCM(x: tip.x - ux * 0.22 + px * 0.10, y: tip.y - uy * 0.22 + py * 0.10)
        let right = PointCM(x: tip.x - ux * 0.22 - px * 0.10, y: tip.y - uy * 0.22 - py * 0.10)
        return .path(PathSpec(action: .draw, segments: [
            .move(pt(left.x, left.y)),
            .line(pt(tip.x, tip.y)),
            .line(pt(right.x, right.y)),
        ]))
    }

    private static func roundedRect(box: DrawingBBox) -> PictureElement {
        let r = 0.12
        return .path(PathSpec(action: .draw, segments: [
            .move(pt(box.minX + r, box.minY)),
            .line(pt(box.maxX - r, box.minY)),
            .arc(startDegrees: -90, endDegrees: 0, radius: r, radiusUnit: .centimeter, yRadius: nil),
            .line(pt(box.maxX, box.maxY - r)),
            .arc(startDegrees: 0, endDegrees: 90, radius: r, radiusUnit: .centimeter, yRadius: nil),
            .line(pt(box.minX + r, box.maxY)),
            .arc(startDegrees: 90, endDegrees: 180, radius: r, radiusUnit: .centimeter, yRadius: nil),
            .line(pt(box.minX, box.minY + r)),
            .arc(startDegrees: 180, endDegrees: 270, radius: r, radiusUnit: .centimeter, yRadius: nil),
            .close,
        ]))
    }

    private static func socket(box: DrawingBBox) -> PictureElement {
        let cx = (box.minX + box.maxX) / 2
        let cy = (box.minY + box.maxY) / 2
        let r = min(box.width, box.height) / 2
        return .path(PathSpec(action: .draw, segments: [
            .move(pt(cx, cy)),
            .arc(startDegrees: -90, endDegrees: 90, radius: r, radiusUnit: .centimeter, yRadius: nil),
        ]))
    }

    private static func diamondMark(at tip: PointCM, toward: PointCM, filled: Bool) -> PictureElement {
        let dx = toward.x - tip.x
        let dy = toward.y - tip.y
        let len = max(hypot(dx, dy), 1e-6)
        let ux = dx / len
        let uy = dy / len
        let px = -uy
        let py = ux
        let a = PointCM(x: tip.x, y: tip.y)
        let b = PointCM(x: tip.x + ux * 0.18 + px * 0.1, y: tip.y + uy * 0.18 + py * 0.1)
        let c = PointCM(x: tip.x + ux * 0.36, y: tip.y + uy * 0.36)
        let d = PointCM(x: tip.x + ux * 0.18 - px * 0.1, y: tip.y + uy * 0.18 - py * 0.1)
        return .path(PathSpec(
            action: filled ? .fillDraw : .draw,
            segments: [
                .move(pt(a.x, a.y)),
                .line(pt(b.x, b.y)),
                .line(pt(c.x, c.y)),
                .line(pt(d.x, d.y)),
                .close,
            ]
        ))
    }

    private static func rect(box: DrawingBBox, fill: Bool) -> PictureElement {
        .path(PathSpec(
            action: fill ? .fillDraw : .draw,
            segments: [
                .move(pt(box.minX, box.minY)),
                .rectangle(pt(box.maxX, box.maxY)),
            ]
        ))
    }

    private static func circle(box: DrawingBBox, fill: Bool) -> PictureElement {
        let cx = (box.minX + box.maxX) / 2
        let cy = (box.minY + box.maxY) / 2
        let r = min(box.width, box.height) / 2
        return .path(PathSpec(
            action: fill ? .fillDraw : .draw,
            segments: [
                .move(pt(cx, cy)),
                .circle(radius: r, unit: .centimeter),
            ]
        ))
    }

    private static func labelNode(text: String, x: Double, y: Double, align: NodeTextAlign) -> PictureElement {
        .node(NodeSpec(
            at: .cartesian(x: x, y: y, unit: .centimeter),
            text: text,
            innerSepCm: 0.02,
            textAlign: align,
            draw: false
        ))
    }

    private static func pt(_ x: Double, _ y: Double) -> Coordinate {
        .cartesian(x: x, y: y, unit: .centimeter)
    }

    private static func midpoint(_ points: [PointCM]) -> PointCM {
        let a = points[0]
        let b = points[points.count - 1]
        return PointCM(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }

    private static func nearEdgeLabelPoint(_ a: PointCM, _ b: PointCM, text: String, nodes: [PlacedDiagramNode], kind: DiagramKind) -> PointCM {
        let mx = (a.x + b.x) / 2
        let my = (a.y + b.y) / 2
        let dx = b.x - a.x
        let dy = b.y - a.y
        let len = max(hypot(dx, dy), 1e-6)
        var nx = -dy / len
        var ny = dx / len
        if (kind == .sequenceDiagram || kind == .communicationDiagram), abs(dx) >= abs(dy) {
            nx = 0
            ny = 1
        }
        return clearLabelPoint(x: mx, y: my, nx: nx, ny: ny, text: text, nodes: nodes)
    }

    private static func endpointLabelPoint(_ pt: PointCM, _ other: PointCM, text: String, nodes: [PlacedDiagramNode], kind: DiagramKind, along: Double = 0.12) -> PointCM {
        let dx = other.x - pt.x
        let dy = other.y - pt.y
        let len = max(hypot(dx, dy), 1e-6)
        let ux = dx / len
        let uy = dy / len
        var nx = -uy
        var ny = ux
        if (kind == .sequenceDiagram || kind == .communicationDiagram), abs(dx) >= abs(dy) {
            nx = 0
            ny = 1
        }
        return clearLabelPoint(x: pt.x + ux * along, y: pt.y + uy * along, nx: nx, ny: ny, text: text, nodes: nodes)
    }

    private static func clearLabelPoint(
        x: Double,
        y: Double,
        nx: Double,
        ny: Double,
        text: String,
        nodes: [PlacedDiagramNode]
    ) -> PointCM {
        let offset = perpendicularClearance(text: text, nx: nx, ny: ny)
        let first = PointCM(x: x + nx * offset, y: y + ny * offset)
        if !labelHitsNode(first, text: text, nodes: nodes) {
            return first
        }
        let flipped = PointCM(x: x - nx * offset, y: y - ny * offset)
        if !labelHitsNode(flipped, text: text, nodes: nodes) {
            return flipped
        }
        let far = offset + 0.22
        let pushed = PointCM(x: x + nx * far, y: y + ny * far)
        if !labelHitsNode(pushed, text: text, nodes: nodes) {
            return pushed
        }
        return PointCM(x: x - nx * far, y: y - ny * far)
    }

    private static func labelHitsNode(_ origin: PointCM, text: String, nodes: [PlacedDiagramNode]) -> Bool {
        let m = LabelMeasure.metrics(for: text)
        let box = DrawingBBox(
            minX: origin.x - m.widthCm / 2,
            minY: origin.y - m.heightCm / 2,
            maxX: origin.x + m.widthCm / 2,
            maxY: origin.y + m.heightCm / 2
        )
        for item in nodes {
            let n = item.box
            let overlapX = min(box.maxX, n.maxX) - max(box.minX, n.minX)
            let overlapY = min(box.maxY, n.maxY) - max(box.minY, n.minY)
            if overlapX > 0.02, overlapY > 0.02 {
                return true
            }
        }
        return false
    }

    private static func perpendicularClearance(text: String, nx: Double, ny: Double) -> Double {
        let m = LabelMeasure.metrics(for: text)
        return abs(nx) * m.widthCm / 2 + abs(ny) * m.heightCm / 2 + 0.10
    }
}

public enum DiagramPaint {
    public static func mathBox(uml source: String, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) throws -> MathBox {
        try mathBox(document: UmlParse.parse(source), measurer: measurer)
    }

    public static func mathBox(
        document: DiagramDocument,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()
    ) throws -> MathBox {
        let layout = DiagramLayout.layout(document, measurer: measurer)
        let picture = DiagramLower.picture(from: layout)
        let program = PictureLower.lower(picture, measurer: measurer)
        return PicturePaint.mathBox(from: program, measurer: measurer)
    }

    public static func mathBox(mermaid source: String, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) throws -> MathBox {
        try mathBox(document: MermaidParse.parse(source), measurer: measurer)
    }
}
