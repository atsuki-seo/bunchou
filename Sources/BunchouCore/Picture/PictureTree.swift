import Foundation

enum PictureTree {
    struct PlacedTreeNode: Sendable {
        var center: PointCM
        var text: String
        var width: Double
        var height: Double
        var draw: Bool
    }

    private struct SubtreeLayout: Sendable {
        var nodes: [PlacedTreeNode]
        var edges: [(PointCM, PointCM)]
        var width: Double
        var height: Double
        var anchor: PointCM
    }

    static func layout(_ spec: TreeSpec) -> ([PlacedTreeNode], [(PointCM, PointCM)]) {
        if spec.mindmap {
            let laid = layoutMindmap(spec)
            let offset = PictureGraph.marginCm
            var nodes = laid.nodes
            for i in nodes.indices {
                nodes[i].center = PointCM(x: nodes[i].center.x + offset, y: nodes[i].center.y + offset)
            }
            let edges = laid.edges.map { (a, b) in
                (
                    PointCM(x: a.x + offset, y: a.y + offset),
                    PointCM(x: b.x + offset, y: b.y + offset)
                )
            }
            return (nodes, edges)
        }
        let laid = layoutSubtree(
            text: spec.rootText,
            children: spec.children,
            draw: spec.nodeDraw,
            levelDistanceCm: spec.levelDistanceCm,
            siblingDistanceCm: spec.siblingDistanceCm
        )
        let offset = PictureGraph.marginCm
        var nodes = laid.nodes
        for i in nodes.indices {
            nodes[i].center = PointCM(x: nodes[i].center.x + offset, y: nodes[i].center.y + offset)
        }
        let edges = laid.edges.map { (a, b) in
            (
                PointCM(x: a.x + offset, y: a.y + offset),
                PointCM(x: b.x + offset, y: b.y + offset)
            )
        }
        return (nodes, edges)
    }

    private static func metrics(text: String, draw: Bool) -> (width: Double, height: Double) {
        let spec = NodeSpec(
            at: .cartesian(x: 0, y: 0, unit: .centimeter),
            text: text,
            innerSepCm: PictureNodeMetrics.defaultInnerSepCm,
            draw: draw
        )
        let m = PictureNodeMetrics.box(for: spec)
        return (m.width, m.height)
    }

    private static func layoutSubtree(
        text: String,
        children: [TreeChildSpec],
        draw: Bool,
        levelDistanceCm: Double,
        siblingDistanceCm: Double
    ) -> SubtreeLayout {
        let (tw, th) = metrics(text: text, draw: draw)
        if children.isEmpty {
            let center = PointCM(x: tw / 2, y: th / 2)
            let node = PlacedTreeNode(center: center, text: text, width: tw, height: th, draw: draw)
            return SubtreeLayout(nodes: [node], edges: [], width: tw, height: th, anchor: center)
        }

        var childLayouts: [SubtreeLayout] = []
        for child in children {
            childLayouts.append(
                layoutSubtree(
                    text: child.text,
                    children: child.children,
                    draw: draw,
                    levelDistanceCm: levelDistanceCm,
                    siblingDistanceCm: siblingDistanceCm
                )
            )
        }

        var childCenters: [PointCM] = []
        var mergedNodes: [PlacedTreeNode] = []
        var mergedEdges: [(PointCM, PointCM)] = []
        var anchorXs: [Double] = []
        if let first = childLayouts.first {
            anchorXs.append(first.anchor.x)
        }
        for idx in 1..<childLayouts.count {
            anchorXs.append(anchorXs[idx - 1] + siblingDistanceCm)
        }
        let totalChildW = (anchorXs.last ?? 0) + (childLayouts.last.map { $0.width - $0.anchor.x } ?? 0)
        for (idx, layout) in childLayouts.enumerated() {
            let shiftX = anchorXs[idx] - layout.anchor.x
            for n in layout.nodes {
                mergedNodes.append(
                    PlacedTreeNode(
                        center: PointCM(x: n.center.x + shiftX, y: n.center.y),
                        text: n.text,
                        width: n.width,
                        height: n.height,
                        draw: n.draw
                    )
                )
            }
            for (a, b) in layout.edges {
                mergedEdges.append((
                    PointCM(x: a.x + shiftX, y: a.y),
                    PointCM(x: b.x + shiftX, y: b.y)
                ))
            }
            childCenters.append(PointCM(x: anchorXs[idx], y: layout.anchor.y))
        }

        let parentX = childCenters.isEmpty ? tw / 2 : (childCenters.first!.x + childCenters.last!.x) / 2
        let childAnchorY = childCenters.map(\.y).max() ?? 0
        let parentY = childAnchorY + levelDistanceCm
        let parentCenter = PointCM(x: parentX, y: parentY)
        mergedNodes.append(PlacedTreeNode(center: parentCenter, text: text, width: tw, height: th, draw: draw))
        for (idx, cc) in childCenters.enumerated() {
            let childRoot = metrics(text: children[idx].text, draw: draw)
            let from = PictureNodeMetrics.borderPoint(
                center: parentCenter,
                width: tw,
                height: th,
                shape: .rectangle,
                toward: cc
            )
            let to = PictureNodeMetrics.borderPoint(
                center: cc,
                width: childRoot.0,
                height: childRoot.1,
                shape: .rectangle,
                toward: parentCenter
            )
            mergedEdges.append((from, to))
        }

        let totalH = parentY + th / 2
        return SubtreeLayout(
            nodes: mergedNodes,
            edges: mergedEdges,
            width: max(totalChildW, tw),
            height: totalH,
            anchor: parentCenter
        )
    }

    private static func mindmapMetrics(text: String, isRoot: Bool, draw: Bool) -> (Double, Double) {
        let spec = NodeSpec(
            at: .cartesian(x: 0, y: 0, unit: .centimeter),
            text: text,
            innerSepCm: 0.035,
            minimumSizeCm: isRoot ? 4.0 : 2.25,
            draw: draw,
            shape: .circle
        )
        let m = PictureNodeMetrics.box(for: spec)
        return (m.width, m.height)
    }

    private static func layoutMindmap(_ spec: TreeSpec) -> SubtreeLayout {
        layoutMindmapSubtree(
            text: spec.rootText,
            children: spec.children,
            isRoot: true,
            draw: spec.nodeDraw,
            levelDistanceCm: spec.mindmapLevelDistanceCm,
            siblingDistanceCm: spec.siblingDistanceCm
        )
    }

    private static func layoutMindmapSubtree(
        text: String,
        children: [TreeChildSpec],
        isRoot: Bool,
        draw: Bool,
        levelDistanceCm: Double,
        siblingDistanceCm: Double
    ) -> SubtreeLayout {
        let (tw, th) = mindmapMetrics(text: text, isRoot: isRoot, draw: draw)
        if children.isEmpty {
            let center = PointCM(x: tw / 2, y: th / 2)
            let node = PlacedTreeNode(center: center, text: text, width: tw, height: th, draw: draw)
            return SubtreeLayout(nodes: [node], edges: [], width: tw, height: th, anchor: center)
        }
        var childLayouts: [SubtreeLayout] = []
        for child in children {
            childLayouts.append(
                layoutMindmapSubtree(
                    text: child.text,
                    children: child.children,
                    isRoot: false,
                    draw: draw,
                    levelDistanceCm: levelDistanceCm,
                    siblingDistanceCm: siblingDistanceCm
                )
            )
        }
        var mergedNodes: [PlacedTreeNode] = []
        var mergedEdges: [(PointCM, PointCM)] = []
        var childCenters: [PointCM] = []
        var anchorXs: [Double] = []
        if let first = childLayouts.first {
            anchorXs.append(first.anchor.x)
        }
        for idx in 1..<childLayouts.count {
            anchorXs.append(anchorXs[idx - 1] + siblingDistanceCm)
        }
        let totalChildW = (anchorXs.last ?? 0) + (childLayouts.last.map { $0.width - $0.anchor.x } ?? 0)
        for (idx, layout) in childLayouts.enumerated() {
            let shiftX = anchorXs[idx] - layout.anchor.x
            for n in layout.nodes {
                mergedNodes.append(
                    PlacedTreeNode(
                        center: PointCM(x: n.center.x + shiftX, y: n.center.y),
                        text: n.text,
                        width: n.width,
                        height: n.height,
                        draw: n.draw
                    )
                )
            }
            for (a, b) in layout.edges {
                mergedEdges.append((
                    PointCM(x: a.x + shiftX, y: a.y),
                    PointCM(x: b.x + shiftX, y: b.y)
                ))
            }
            childCenters.append(PointCM(x: anchorXs[idx], y: layout.anchor.y))
        }
        let parentX = childCenters.isEmpty ? tw / 2 : (childCenters.first!.x + childCenters.last!.x) / 2
        let childAnchorY = childCenters.map(\.y).max() ?? 0
        let parentY = childAnchorY + levelDistanceCm
        let parentCenter = PointCM(x: parentX, y: parentY)
        mergedNodes.append(PlacedTreeNode(center: parentCenter, text: text, width: tw, height: th, draw: draw))
        for cc in childCenters {
            mergedEdges.append((parentCenter, cc))
        }
        let minX = min(parentCenter.x - tw / 2, mergedNodes.map { $0.center.x - $0.width / 2 }.min() ?? 0)
        let maxX = max(parentCenter.x + tw / 2, mergedNodes.map { $0.center.x + $0.width / 2 }.max() ?? tw)
        let totalH = parentY + th / 2
        return SubtreeLayout(
            nodes: mergedNodes,
            edges: mergedEdges,
            width: max(maxX - minX, totalChildW, tw),
            height: totalH,
            anchor: parentCenter
        )
    }
}