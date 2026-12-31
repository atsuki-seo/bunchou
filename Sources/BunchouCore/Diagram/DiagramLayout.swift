import Foundation

struct PlacedDiagramNode: Sendable {
    var node: DiagramNode
    var box: DrawingBBox
}

struct PlacedDiagramEdge: Sendable {
    var edge: DiagramEdge
    var points: [PointCM]
}

struct DiagramGuide: Sendable {
    enum Kind: Sendable {
        case lifeline
        case frame
        case waveform
        case axis
        case separator
        case actor
    }

    var kind: Kind
    var points: [PointCM]
    var label: String?
    var dashed: Bool
}

struct DiagramLayoutResult: Sendable {
    var kind: DiagramKind
    var nodes: [PlacedDiagramNode]
    var edges: [PlacedDiagramEdge]
    var guides: [DiagramGuide]
}

enum DiagramLayout {
    static let lineH = 0.32
    static let padX = 0.22
    static let padY = 0.16
    static let gapX = 1.1
    static let gapY = 0.7

    static func layout(_ document: DiagramDocument) -> DiagramLayoutResult {
        switch document.layoutFamily {
        case .compoundGraph:
            return layoutCompound(document)
        case .controlFlow:
            return layoutControlFlow(document)
        case .sequence:
            return layoutSequence(document)
        case .timing:
            return layoutTiming(document)
        }
    }

    static func size(of node: DiagramNode) -> (width: Double, height: Double) {
        switch node.shape {
        case .initial, .finalState:
            return (0.36, 0.36)
        case .port:
            return (0.28, 0.28)
        case .provided, .required:
            return (0.55, 0.55)
        case .bar:
            return (1.4, 0.16)
        case .actor:
            return (1.1, 1.5)
        case .circle:
            return (0.9, 0.9)
        default:
            break
        }
        var lines = [node.label]
        if let stereotype = node.stereotype, !stereotype.isEmpty {
            lines.insert("«\(stereotype)»", at: 0)
        }
        for compartment in node.compartments {
            lines.append(contentsOf: compartment.lines)
        }
        let longest = lines.map(\.count).max() ?? 1
        var width = max(1.6, Double(longest) * 0.18 + padX * 2)
        var height = padY * 2 + Double(max(lines.count, 1)) * lineH
        if node.shape == .ellipse {
            width += 0.4
            height += 0.2
        }
        if node.shape == .diamond {
            width += 0.5
            height += 0.35
        }
        if node.shape == .package {
            height += 0.28
        }
        if node.shape == .node3d {
            width += 0.25
            height += 0.25
        }
        if !node.compartments.isEmpty {
            height += Double(node.compartments.count) * 0.08
        }
        if node.isAbstract {
            height += lineH
        }
        return (width, height)
    }

    private static func layoutCompound(_ document: DiagramDocument) -> DiagramLayoutResult {
        let children = Dictionary(grouping: document.nodes.filter { $0.parentId != nil }, by: { $0.parentId! })
        let roots = document.nodes.filter { $0.parentId == nil }
        var placed: [String: PlacedDiagramNode] = [:]
        layoutLayered(
            nodes: roots.isEmpty ? document.nodes : roots,
            edges: document.edges,
            originX: 0.3,
            originTop: 0,
            vertical: false,
            children: children,
            into: &placed
        )
        for node in document.nodes where placed[node.id] == nil {
            let sz = size(of: node)
            placed[node.id] = PlacedDiagramNode(
                node: node,
                box: DrawingBBox(minX: 0.3, minY: -sz.height, maxX: 0.3 + sz.width, maxY: 0)
            )
        }
        pinPortsAndInterfaces(document: document, placed: &placed)
        return DiagramLayoutResult(
            kind: document.kind,
            nodes: document.nodes.compactMap { placed[$0.id] },
            edges: routeEdges(document.edges.filter { edge in
                placed[edge.from]?.node.shape != .provided && placed[edge.to]?.node.shape != .provided
                    && placed[edge.from]?.node.shape != .required && placed[edge.to]?.node.shape != .required
            }, placed: placed),
            guides: compartmentGuides(placed: placed)
        )
    }

    private static func layoutControlFlow(_ document: DiagramDocument) -> DiagramLayoutResult {
        var nodes = document.nodes
        rewriteStarEndpoints(document: document, nodes: &nodes)
        var placed: [String: PlacedDiagramNode] = [:]
        let edges = resolvedControlEdges(document.edges, nodes: nodes)
        let children = Dictionary(grouping: nodes.filter { $0.parentId != nil }, by: { $0.parentId! })
        layoutLayered(
            nodes: nodes.filter { $0.parentId == nil },
            edges: edges,
            originX: 0.4,
            originTop: 0,
            vertical: true,
            children: children,
            into: &placed
        )
        for node in nodes where placed[node.id] == nil {
            let sz = size(of: node)
            placed[node.id] = PlacedDiagramNode(
                node: node,
                box: DrawingBBox(minX: 0.4, minY: -sz.height, maxX: 0.4 + sz.width, maxY: 0)
            )
        }
        return DiagramLayoutResult(
            kind: document.kind,
            nodes: nodes.compactMap { placed[$0.id] },
            edges: routeEdges(edges, placed: placed),
            guides: []
        )
    }

    private static func layoutSequence(_ document: DiagramDocument) -> DiagramLayoutResult {
        let names = document.participants.isEmpty ? document.nodes.map(\.id) : document.participants
        var placed: [String: PlacedDiagramNode] = [:]
        var x = 0.4
        let headH = 0.7
        let messageSpan = max(Double(document.messages.count), 1) * 0.7 + 0.8
        let top = headH + messageSpan
        let bottom = 0.0
        for name in names {
            let node = document.nodes.first(where: { $0.id == name }) ?? DiagramNode(id: name, label: name)
            let sz = size(of: node)
            let width = max(sz.width, 1.8)
            placed[name] = PlacedDiagramNode(
                node: node,
                box: DrawingBBox(minX: x, minY: top - headH, maxX: x + width, maxY: top)
            )
            x += width + 1.3
        }
        var guides: [DiagramGuide] = []
        for name in names {
            guard let box = placed[name]?.box else { continue }
            let cx = (box.minX + box.maxX) / 2
            guides.append(DiagramGuide(
                kind: .lifeline,
                points: [PointCM(x: cx, y: box.minY), PointCM(x: cx, y: bottom)],
                label: nil,
                dashed: true
            ))
        }
        var edges: [PlacedDiagramEdge] = []
        for (i, message) in document.messages.enumerated() {
            guard let a = placed[message.from]?.box, let b = placed[message.to]?.box else { continue }
            let y = top - headH - 0.55 - Double(i) * 0.7
            let x1 = (a.minX + a.maxX) / 2
            let x2 = (b.minX + b.maxX) / 2
            edges.append(PlacedDiagramEdge(
                edge: DiagramEdge(
                    from: message.from,
                    to: message.to,
                    relation: message.dashed ? .returnMessage : .message,
                    label: message.text,
                    dashed: message.dashed,
                    async: message.async
                ),
                points: [PointCM(x: x1, y: y), PointCM(x: x2, y: y)]
            ))
        }
        for activation in document.activations {
            guard let box = placed[activation.participant]?.box else { continue }
            let cx = (box.minX + box.maxX) / 2
            let startY = top - headH - 0.45 - Double(activation.startIndex) * 0.7
            let endY = top - headH - 0.95 - Double(activation.endIndex) * 0.7
            guides.append(DiagramGuide(
                kind: .frame,
                points: [
                    PointCM(x: cx - 0.12, y: startY),
                    PointCM(x: cx + 0.12, y: startY),
                    PointCM(x: cx + 0.12, y: endY),
                    PointCM(x: cx - 0.12, y: endY),
                    PointCM(x: cx - 0.12, y: startY),
                ],
                label: nil,
                dashed: false
            ))
        }
        for fragment in document.fragments {
            let startY = top - headH - 0.25 - Double(fragment.startIndex) * 0.7
            let endY = top - headH - 0.85 - Double(fragment.endIndex) * 0.7
            let minX = (placed.values.map(\.box.minX).min() ?? 0.2) - 0.2
            let maxX = (placed.values.map(\.box.maxX).max() ?? 4) + 0.2
            guides.append(DiagramGuide(
                kind: .frame,
                points: [
                    PointCM(x: minX, y: startY),
                    PointCM(x: maxX, y: startY),
                    PointCM(x: maxX, y: endY),
                    PointCM(x: minX, y: endY),
                    PointCM(x: minX, y: startY),
                ],
                label: "\(fragment.kind) \(fragment.label)",
                dashed: false
            ))
        }
        return DiagramLayoutResult(kind: document.kind, nodes: names.compactMap { placed[$0] }, edges: edges, guides: guides)
    }

    private static func layoutTiming(_ document: DiagramDocument) -> DiagramLayoutResult {
        var placed: [String: PlacedDiagramNode] = [:]
        var guides: [DiagramGuide] = []
        let left = 2.4
        var y = 1.2
        let maxTime = document.signals.flatMap(\.events).map(\.time).max() ?? 1
        let scale = 3.6 / max(maxTime, 1)
        for signal in document.signals {
            let node = DiagramNode(id: signal.name, label: signal.name)
            placed[signal.name] = PlacedDiagramNode(
                node: node,
                box: DrawingBBox(minX: 0.2, minY: y - 0.7, maxX: 2.0, maxY: y)
            )
            var points: [PointCM] = []
            var lastHigh = false
            let base = y - 0.62
            let high = y - 0.18
            if signal.events.isEmpty {
                points = [PointCM(x: left, y: base), PointCM(x: left + 3.6, y: base)]
            } else {
                var cursor = left
                points.append(PointCM(x: cursor, y: base))
                for event in signal.events {
                    let x = left + event.time * scale
                    let isHigh = ["high", "1", "true", "on"].contains(event.value.lowercased())
                    points.append(PointCM(x: x, y: lastHigh ? high : base))
                    points.append(PointCM(x: x, y: isHigh ? high : base))
                    lastHigh = isHigh
                    cursor = x
                }
                points.append(PointCM(x: left + 3.8, y: lastHigh ? high : base))
            }
            guides.append(DiagramGuide(kind: .waveform, points: points, label: signal.name, dashed: false))
            y -= 1.0
        }
        guides.append(DiagramGuide(
            kind: .axis,
            points: [PointCM(x: left, y: y + 0.2), PointCM(x: left + 3.8, y: y + 0.2)],
            label: "t",
            dashed: false
        ))
        var edges: [PlacedDiagramEdge] = []
        for message in document.messages {
            edges.append(PlacedDiagramEdge(
                edge: DiagramEdge(from: message.from, to: message.to, relation: .message, label: message.text, dashed: message.dashed),
                points: [PointCM(x: left, y: y), PointCM(x: left + 2, y: y)]
            ))
        }
        return DiagramLayoutResult(kind: document.kind, nodes: Array(placed.values), edges: edges, guides: guides)
    }

    private static func layoutLayered(
        nodes: [DiagramNode],
        edges: [DiagramEdge],
        originX: Double,
        originTop: Double,
        vertical: Bool,
        children: [String: [DiagramNode]],
        into placed: inout [String: PlacedDiagramNode]
    ) {
        guard !nodes.isEmpty else { return }
        let ids = Set(nodes.map(\.id))
        var incoming: [String: Int] = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, 0) })
        var outgoing: [String: [String]] = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, []) })
        for edge in edges where ids.contains(edge.from) && ids.contains(edge.to) && edge.from != edge.to {
            incoming[edge.to, default: 0] += 1
            outgoing[edge.from, default: []].append(edge.to)
        }
        var layer: [String: Int] = [:]
        var queue = nodes.filter { (incoming[$0.id] ?? 0) == 0 }.map(\.id)
        if queue.isEmpty { queue = [nodes[0].id] }
        for id in queue { layer[id] = 0 }
        var seen = Set(queue)
        var cursor = 0
        while cursor < queue.count {
            let id = queue[cursor]
            cursor += 1
            for next in outgoing[id] ?? [] {
                layer[next] = max(layer[next] ?? 0, (layer[id] ?? 0) + 1)
                if seen.insert(next).inserted {
                    queue.append(next)
                }
            }
        }
        for node in nodes where layer[node.id] == nil {
            layer[node.id] = 0
        }
        let grouped = Dictionary(grouping: nodes, by: { layer[$0.id] ?? 0 })
        let layers = grouped.keys.sorted()
        var layerOffset = vertical ? originTop : originX
        for key in layers {
            let row = grouped[key] ?? []
            var cross = vertical ? originX : originTop
            var layerThickness = 0.0
            for node in row {
                var sz = size(of: node)
                if let kids = children[node.id], !kids.isEmpty {
                    var childPlaced: [String: PlacedDiagramNode] = [:]
                    layoutLayered(
                        nodes: kids,
                        edges: edges,
                        originX: 0,
                        originTop: 0,
                        vertical: false,
                        children: children,
                        into: &childPlaced
                    )
                    let minX = childPlaced.values.map(\.box.minX).min() ?? 0
                    let maxX = childPlaced.values.map(\.box.maxX).max() ?? sz.width
                    let minY = childPlaced.values.map(\.box.minY).min() ?? -sz.height
                    let maxY = childPlaced.values.map(\.box.maxY).max() ?? 0
                    sz.width = max(sz.width, maxX - minX + 0.5)
                    sz.height = max(sz.height, maxY - minY + 0.7)
                    let box: DrawingBBox
                    if vertical {
                        box = DrawingBBox(minX: cross, minY: layerOffset - sz.height, maxX: cross + sz.width, maxY: layerOffset)
                    } else {
                        box = DrawingBBox(minX: layerOffset, minY: cross - sz.height, maxX: layerOffset + sz.width, maxY: cross)
                    }
                    placed[node.id] = PlacedDiagramNode(node: node, box: box)
                    let dx = box.minX + 0.25 - minX
                    let dy = box.maxY - 0.45 - maxY
                    for (cid, child) in childPlaced {
                        placed[cid] = PlacedDiagramNode(
                            node: child.node,
                            box: DrawingBBox(
                                minX: child.box.minX + dx,
                                minY: child.box.minY + dy,
                                maxX: child.box.maxX + dx,
                                maxY: child.box.maxY + dy
                            )
                        )
                    }
                } else {
                    let box: DrawingBBox
                    if vertical {
                        box = DrawingBBox(minX: cross, minY: layerOffset - sz.height, maxX: cross + sz.width, maxY: layerOffset)
                    } else {
                        box = DrawingBBox(minX: layerOffset, minY: cross - sz.height, maxX: layerOffset + sz.width, maxY: cross)
                    }
                    placed[node.id] = PlacedDiagramNode(node: node, box: box)
                }
                if vertical {
                    cross += sz.width + gapX
                    layerThickness = max(layerThickness, sz.height)
                } else {
                    cross -= sz.height + gapY
                    layerThickness = max(layerThickness, sz.width)
                }
            }
            if vertical {
                layerOffset -= layerThickness + gapY
            } else {
                layerOffset += layerThickness + gapX
            }
        }
    }

    private static func routeEdges(_ edges: [DiagramEdge], placed: [String: PlacedDiagramNode]) -> [PlacedDiagramEdge] {
        edges.compactMap { edge in
            guard let a = placed[edge.from]?.box, let b = placed[edge.to]?.box else { return nil }
            let start = borderPoint(from: a, toward: b)
            let end = borderPoint(from: b, toward: a)
            return PlacedDiagramEdge(edge: edge, points: [start, end])
        }
    }

    private static func borderPoint(from box: DrawingBBox, toward other: DrawingBBox) -> PointCM {
        let cx = (box.minX + box.maxX) / 2
        let cy = (box.minY + box.maxY) / 2
        let ox = (other.minX + other.maxX) / 2
        let oy = (other.minY + other.maxY) / 2
        let dx = ox - cx
        let dy = oy - cy
        if abs(dx) > abs(dy) {
            return PointCM(x: dx >= 0 ? box.maxX : box.minX, y: cy)
        }
        return PointCM(x: cx, y: dy >= 0 ? box.maxY : box.minY)
    }

    private static func compartmentGuides(placed: [String: PlacedDiagramNode]) -> [DiagramGuide] {
        var guides: [DiagramGuide] = []
        for item in placed.values where !item.node.compartments.isEmpty {
            var y = item.box.maxY - padY - lineH
            if item.node.stereotype != nil { y -= lineH }
            guides.append(DiagramGuide(
                kind: .separator,
                points: [PointCM(x: item.box.minX, y: y), PointCM(x: item.box.maxX, y: y)],
                label: nil,
                dashed: false
            ))
            for compartment in item.node.compartments.dropLast() {
                y -= Double(compartment.lines.count) * lineH + 0.08
                guides.append(DiagramGuide(
                    kind: .separator,
                    points: [PointCM(x: item.box.minX, y: y), PointCM(x: item.box.maxX, y: y)],
                    label: nil,
                    dashed: false
                ))
            }
        }
        return guides
    }

    private static func pinPortsAndInterfaces(document: DiagramDocument, placed: inout [String: PlacedDiagramNode]) {
        for node in document.nodes where node.shape == .port || node.shape == .provided || node.shape == .required {
            guard let parentId = node.parentId, let parent = placed[parentId]?.box else { continue }
            let sz = size(of: node)
            let box: DrawingBBox
            switch node.shape {
            case .port:
                box = DrawingBBox(
                    minX: parent.maxX - sz.width / 2,
                    minY: (parent.minY + parent.maxY) / 2 - sz.height / 2,
                    maxX: parent.maxX + sz.width / 2,
                    maxY: (parent.minY + parent.maxY) / 2 + sz.height / 2
                )
            case .provided:
                box = DrawingBBox(
                    minX: parent.maxX + 0.35,
                    minY: parent.maxY - sz.height - 0.1,
                    maxX: parent.maxX + 0.35 + sz.width,
                    maxY: parent.maxY - 0.1
                )
            default:
                box = DrawingBBox(
                    minX: parent.maxX + 0.35,
                    minY: parent.minY + 0.1,
                    maxX: parent.maxX + 0.35 + sz.width,
                    maxY: parent.minY + 0.1 + sz.height
                )
            }
            placed[node.id] = PlacedDiagramNode(node: node, box: box)
        }
        _ = document
    }

    private static func rewriteStarEndpoints(document: DiagramDocument, nodes: inout [DiagramNode]) {
        if document.edges.contains(where: { $0.from == "[*]" }) && !nodes.contains(where: { $0.shape == .initial }) {
            nodes.append(DiagramNode(id: "[*]", label: "", shape: .initial))
        }
        if document.edges.contains(where: { $0.to == "[*]" }) && !nodes.contains(where: { $0.shape == .finalState }) {
            nodes.append(DiagramNode(id: "[*]-end", label: "", shape: .finalState))
        }
    }

    private static func resolvedControlEdges(_ edges: [DiagramEdge], nodes: [DiagramNode]) -> [DiagramEdge] {
        let startId = nodes.first(where: { $0.shape == .initial })?.id ?? "[*]"
        let endId = nodes.first(where: { $0.shape == .finalState })?.id ?? "[*]-end"
        return edges.map { edge in
            var next = edge
            if edge.from == "[*]" { next.from = startId }
            if edge.to == "[*]" { next.to = endId }
            return next
        }
    }
}
