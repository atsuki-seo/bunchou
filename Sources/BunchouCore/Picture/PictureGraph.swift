import Foundation

enum PictureGraph {
    static let chainGapCm = 1.0
    static let marginCm = 0.02
    static let graphInnerSepCm = 0.032

    struct PlacedNode: Sendable {
        var name: String
        var center: PointCM
        var width: Double
        var height: Double
    }

    static func nodeNames(from edges: [GraphEdgeDecl]) -> [String] {
        var order: [String] = []
        var seen = Set<String>()
        for e in edges {
            if seen.insert(e.from).inserted { order.append(e.from) }
            if seen.insert(e.to).inserted { order.append(e.to) }
        }
        return order
    }

    static func metrics(
        for name: String,
        style: GraphNodeStyle,
        measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()
    ) -> (width: Double, height: Double) {
        var spec = NodeSpec(
            at: .cartesian(x: 0, y: 0, unit: .centimeter),
            text: name,
            innerSepCm: PictureNodeMetrics.defaultInnerSepCm,
            draw: style.draw,
            fill: style.fill,
            shape: style.shape
        )
        if style.shape == .circle {
            spec.minimumSizeCm = 0.55
        }
        return PictureNodeMetrics.box(for: spec, measurer: measurer)
    }

    static func borderPoint(on node: PlacedNode, toward other: PointCM, shape: NodeShapeKind) -> PointCM {
        PictureNodeMetrics.borderPoint(
            center: node.center,
            width: node.width,
            height: node.height,
            shape: shape,
            toward: other
        )
    }

    static func layout(_ spec: GraphSpec, measurer: TextMeasuring = LabelMeasure.sharedMathMeasurer()) -> [PlacedNode] {
        let names = nodeNames(from: spec.edges)
        switch spec.layout {
        case .chain:
            return layoutChain(names: names, style: spec.nodeStyle, measurer: measurer)
        case .layered:
            return layoutLayered(spec: spec, names: names, measurer: measurer)
        case .necklace:
            return layoutNecklace(names: names, style: spec.nodeStyle, measurer: measurer)
        }
    }

    private static func layoutChain(names: [String], style: GraphNodeStyle, measurer: TextMeasuring) -> [PlacedNode] {
        var placed: [PlacedNode] = []
        var xCursor = marginCm
        let maxH = names.map { metrics(for: $0, style: style, measurer: measurer).height }.max() ?? 0.45
        let cy = marginCm + maxH / 2
        for name in names {
            let m = metrics(for: name, style: style, measurer: measurer)
            let cx = xCursor + m.width / 2
            placed.append(PlacedNode(name: name, center: PointCM(x: cx, y: cy), width: m.width, height: m.height))
            xCursor += chainGapCm
        }
        return placed
    }

    private static func layoutLayered(spec: GraphSpec, names: [String], measurer: TextMeasuring) -> [PlacedNode] {
        guard !names.isEmpty else { return [] }
        var layerOf: [String: Int] = [:]
        for n in names { layerOf[n] = 0 }
        var changed = true
        while changed {
            changed = false
            for e in spec.edges {
                let next = (layerOf[e.from] ?? 0) + 1
                if next > (layerOf[e.to] ?? 0) {
                    layerOf[e.to] = next
                    changed = true
                }
            }
        }
        let maxLayer = layerOf.values.max() ?? 0
        var layers: [[String]] = Array(repeating: [], count: maxLayer + 1)
        for n in names {
            layers[layerOf[n] ?? 0].append(n)
        }

        let maxH = names.map { metrics(for: $0, style: spec.nodeStyle, measurer: measurer).height }.max() ?? 0.45
        var placed: [PlacedNode] = []
        for (rowIdx, row) in layers.enumerated() {
            let widths = row.map { metrics(for: $0, style: spec.nodeStyle, measurer: measurer).width }
            let rowW = (row.isEmpty ? 0 : widths.reduce(0, +) / Double(row.count)) + chainGapCm * Double(max(0, row.count - 1))
            let cy = marginCm + maxH / 2 + Double(maxLayer - rowIdx) * chainGapCm
            var xLeft = marginCm
            if rowW < chainGapCm {
                xLeft = marginCm
            }
            for (i, name) in row.enumerated() {
                let m = metrics(for: name, style: spec.nodeStyle, measurer: measurer)
                let cx = xLeft + Double(i) * chainGapCm + m.width / 2
                placed.append(PlacedNode(name: name, center: PointCM(x: cx, y: cy), width: m.width, height: m.height))
            }
        }
        return placed
    }

    private static func layoutNecklace(names: [String], style: GraphNodeStyle, measurer: TextMeasuring) -> [PlacedNode] {
        guard !names.isEmpty else { return [] }
        _ = metrics(for: names[0], style: style, measurer: measurer)
        let radius = 0.48
        let cx0 = 0.67
        let cy0 = 0.58
        var placed: [PlacedNode] = []
        for (i, name) in names.enumerated() {
            let m = metrics(for: name, style: style, measurer: measurer)
            let angle = -.pi / 2 + 2 * .pi * Double(i) / Double(names.count)
            let cx = cx0 + radius * cos(angle)
            let cy = cy0 + radius * sin(angle)
            placed.append(PlacedNode(name: name, center: PointCM(x: cx, y: cy), width: m.width, height: m.height))
        }
        return placed
    }

    static func anchorPoint(on node: PlacedNode, anchor: NodeAnchor) -> PointCM {
        let hx = node.width / 2
        let hy = node.height / 2
        switch anchor {
        case .center: return node.center
        case .north: return PointCM(x: node.center.x, y: node.center.y + hy)
        case .south: return PointCM(x: node.center.x, y: node.center.y - hy)
        case .east: return PointCM(x: node.center.x + hx, y: node.center.y)
        case .west: return PointCM(x: node.center.x - hx, y: node.center.y)
        case .northEast: return PointCM(x: node.center.x + hx, y: node.center.y + hy)
        case .northWest: return PointCM(x: node.center.x - hx, y: node.center.y + hy)
        case .southEast: return PointCM(x: node.center.x + hx, y: node.center.y - hy)
        case .southWest: return PointCM(x: node.center.x - hx, y: node.center.y - hy)
        default: return node.center
        }
    }

    static func parseGraphBody(_ body: String) -> [GraphEdgeDecl] {
        var edges: [GraphEdgeDecl] = []
        let chars = Array(body)
        var i = 0
        var frontier: [String] = []

        func skipSpace() {
            while i < chars.count, chars[i].isWhitespace { i += 1 }
        }

        func readIdent() -> String? {
            skipSpace()
            guard i < chars.count, chars[i].isLetter else { return nil }
            let start = i
            while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" { i += 1 }
            return String(chars[start..<i])
        }

        func readGroup() -> [String] {
            skipSpace()
            guard i < chars.count, chars[i] == "{" else {
                if let one = readIdent() { return [one] }
                return []
            }
            i += 1
            var names: [String] = []
            while i < chars.count, chars[i] != "}" {
                if let n = readIdent() {
                    names.append(n)
                } else {
                    i += 1
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "}" { i += 1 }
            return names
        }

        skipSpace()
        frontier = readGroup()
        if frontier.isEmpty, let n = readIdent() { frontier = [n] }

        while i < chars.count {
            skipSpace()
            guard i + 1 < chars.count, chars[i] == "-", chars[i + 1] == ">" else { break }
            i += 2
            skipSpace()
            var label: String?
            if i < chars.count, chars[i] == "[" {
                i += 1
                if i < chars.count, chars[i] == "\"" {
                    i += 1
                    let start = i
                    while i < chars.count, chars[i] != "\"" { i += 1 }
                    label = String(chars[start..<i])
                    if i < chars.count, chars[i] == "\"" { i += 1 }
                }
                while i < chars.count, chars[i] != "]" { i += 1 }
                if i < chars.count, chars[i] == "]" { i += 1 }
                skipSpace()
            }
            let targets = readGroup()
            guard !targets.isEmpty, !frontier.isEmpty else { break }
            for from in frontier {
                for to in targets {
                    edges.append(GraphEdgeDecl(from: from, to: to, label: label))
                }
            }
            frontier = targets
            label = nil
        }
        return edges
    }
}