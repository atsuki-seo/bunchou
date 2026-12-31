import Foundation
@testable import BunchouCore

enum UmlCoverageOracle {
    struct LineSeg {
        var x1: Double
        var y1: Double
        var x2: Double
        var y2: Double
        var dashed: Bool
        var length: Double { hypot(x2 - x1, y2 - y1) }
    }

    static func glyphs(_ box: MathBox) -> String {
        glyphList(box).map(\.text).joined(separator: "\n")
    }

    static func glyphList(_ box: MathBox) -> [(text: String, x: Double, y: Double, size: Double)] {
        box.draws.compactMap { draw in
            if case .glyph(let text, _, let size) = draw.kind {
                return (text, draw.x, draw.y, size)
            }
            return nil
        }
    }

    static func lines(_ box: MathBox) -> [LineSeg] {
        box.draws.compactMap { draw in
            if case .line(let x2, let y2, _, let dashed) = draw.kind {
                return LineSeg(x1: draw.x, y1: draw.y, x2: x2, y2: y2, dashed: dashed)
            }
            return nil
        }
    }

    static func evaluate(_ name: String, box: MathBox, document: DiagramDocument) -> Bool {
        switch name {
        case "has-strokes":
            return lines(box).contains { $0.length > 4 }
        case "compartment-separator":
            return lines(box).contains { abs($0.y1 - $0.y2) < 0.8 && $0.length > 8 }
        case "hollow-triangle-tip":
            let tips = triangleTips(box)
            return tips.contains { !$0.filled } && !tips.contains { $0.filled } && !hasLatexNotch(box)
        case "filled-triangle-tip":
            return triangleTips(box).contains { $0.filled }
        case "hollow-diamond":
            let marks = diamonds(box)
            return marks.contains(false) && !marks.contains(true)
        case "filled-diamond":
            return diamonds(box).contains(true)
        case "solid-edge":
            return lines(box).contains { !$0.dashed && $0.length > 6 }
        case "dashed-edge":
            return lines(box).contains { $0.dashed && $0.length > 6 }
        case "open-arrow-tip":
            return openArrowTips(box) > 0 && box.fills.filter { $0.points.count <= 4 }.isEmpty
        case "filled-arrow-tip":
            return box.fills.contains { $0.points.count == 3 || $0.points.count == 4 }
        case "underline-label":
            return hasUnderline(box)
        case "package-tab":
            return hasPackageTab(box)
        case "child-inside-parent":
            return childrenInsideParents(document)
        case "component-icon":
            return hasComponentIcon(box)
        case "lollipop":
            return document.nodes.contains { $0.shape == .provided } && circleCount(box) >= 1
        case "socket":
            return document.nodes.contains { $0.shape == .required } && hasSocket(box)
        case "port-on-boundary":
            return portOnBoundary(document)
        case "cube-node":
            return lines(box).contains { abs($0.x1 - $0.x2) > 1 && abs($0.y1 - $0.y2) > 1 && $0.length > 2 }
        case "actor-stick":
            return document.nodes.contains { $0.shape == .actor } && circleCount(box) >= 1 && lines(box).count >= 8
        case "rounded-rect":
            return hasRoundedRect(box)
        case "filled-circle":
            return box.fills.contains { $0.points.count >= 8 }
        case "bullseye":
            return box.fills.contains { $0.points.count >= 8 } && circleCount(box) >= 1
        case "lifeline-dashed":
            return lines(box).filter { $0.dashed && abs($0.x1 - $0.x2) < 1.2 && $0.length > 8 }.count >= 1
        case "fragment-frame":
            return glyphs(box).contains("alt") && lines(box).filter { abs($0.y1 - $0.y2) < 0.8 && $0.length > 20 }.count >= 2
        case "activation-bar":
            return hasActivation(box)
        case "horizontal-message":
            return lines(box).contains { abs($0.y1 - $0.y2) < 1.0 && $0.length > 8 }
        case "waveform":
            return hasWaveform(box)
        case "waveform-level-change":
            let ys = lines(box).flatMap { [$0.y1, $0.y2] }
            return (ys.max() ?? 0) - (ys.min() ?? 0) > 4
        case "time-axis":
            return glyphs(box).contains("t") && lines(box).contains { abs($0.y1 - $0.y2) < 1.0 && $0.length > 8 }
        case "abstract-mark":
            return glyphs(box).contains("{abstract}")
        default:
            return false
        }
    }

    private static func hypot(_ x: Double, _ y: Double) -> Double { (x * x + y * y).squareRoot() }

    private static func near(_ a: (Double, Double), _ b: (Double, Double), eps: Double = 1.4) -> Bool {
        hypot(a.0 - b.0, a.1 - b.1) < eps
    }

    private static func triangleTips(_ box: MathBox) -> [(filled: Bool, tip: (Double, Double))] {
        var out: [(Bool, (Double, Double))] = []
        for fill in box.fills where fill.points.count == 3 || fill.points.count == 4 {
            if let tip = fill.points.first {
                out.append((true, (tip.x, tip.y)))
            }
        }
        let segs = lines(box).filter { $0.length < 14 && $0.length > 2 }
        for i in 0..<segs.count {
            for j in (i + 1)..<segs.count {
                for k in (j + 1)..<segs.count {
                    let trio = [segs[i], segs[j], segs[k]]
                    if let tip = closedTriangleTip(trio) {
                        out.append((false, tip))
                    }
                }
            }
        }
        return out
    }

    private static func closedTriangleTip(_ segs: [LineSeg]) -> (Double, Double)? {
        var pts: [(Double, Double)] = []
        for seg in segs {
            pts.append((seg.x1, seg.y1))
            pts.append((seg.x2, seg.y2))
        }
        var unique: [(Double, Double)] = []
        for p in pts {
            if !unique.contains(where: { near($0, p) }) { unique.append(p) }
        }
        guard unique.count == 3 else { return nil }
        return unique[0]
    }

    private static func hasLatexNotch(_ box: MathBox) -> Bool {
        let segs = lines(box).filter { $0.length < 8 }
        return segs.count >= 4 && triangleTips(box).filter { !$0.filled }.isEmpty
    }

    private static func diamonds(_ box: MathBox) -> [Bool] {
        var out: [Bool] = []
        if box.fills.contains(where: { $0.points.count == 5 || $0.points.count == 4 }) {
            out.append(true)
        }
        let segs = lines(box).filter { $0.length < 12 && $0.length > 2 }
        if segs.count >= 4 {
            for i in 0..<segs.count {
                var used = 1
                var cursor = (segs[i].x2, segs[i].y2)
                var seen = Set([i])
                while used < 4 {
                    guard let next = segs.enumerated().first(where: { idx, seg in
                        !seen.contains(idx) && (near((seg.x1, seg.y1), cursor) || near((seg.x2, seg.y2), cursor))
                    }) else { break }
                    seen.insert(next.offset)
                    cursor = near((next.element.x1, next.element.y1), cursor) ? (next.element.x2, next.element.y2) : (next.element.x1, next.element.y1)
                    used += 1
                }
                if used == 4 && near(cursor, (segs[i].x1, segs[i].y1)) {
                    out.append(false)
                    break
                }
            }
        }
        return out
    }

    private static func hasArrowAtOppositeEnd(_ box: MathBox) -> Bool {
        hasLatexNotch(box) || openArrowTips(box) > 0
    }

    private static func openArrowTips(_ box: MathBox) -> Int {
        let segs = lines(box).filter { $0.length < 10 && $0.length > 1.5 }
        var count = 0
        for i in 0..<segs.count {
            for j in (i + 1)..<segs.count {
                if near((segs[i].x1, segs[i].y1), (segs[j].x1, segs[j].y1))
                    || near((segs[i].x1, segs[i].y1), (segs[j].x2, segs[j].y2))
                    || near((segs[i].x2, segs[i].y2), (segs[j].x1, segs[j].y1))
                    || near((segs[i].x2, segs[i].y2), (segs[j].x2, segs[j].y2)) {
                    count += 1
                }
            }
        }
        return count
    }

    private static func hasUnderline(_ box: MathBox) -> Bool {
        let labels = glyphList(box)
        let segs = lines(box)
        for label in labels where label.text.contains(":") {
            let width = max(Double(label.text.count) * label.size * 0.45, label.size)
            if segs.contains(where: { seg in
                abs(seg.y1 - seg.y2) < 1.0
                    && abs(seg.y1 - (label.y - 1.2)) < 5
                    && min(seg.x1, seg.x2) <= label.x + 2
                    && max(seg.x1, seg.x2) >= label.x + width * 0.35
            }) {
                return true
            }
        }
        return false
    }

    private static func hasPackageTab(_ box: MathBox) -> Bool {
        lines(box).filter { abs($0.y1 - $0.y2) < 0.8 && $0.length > 4 }.count >= 4
    }

    private static func hasWaveform(_ box: MathBox) -> Bool {
        let segs = lines(box).filter { $0.length > 2 }
        let verts = segs.filter { abs($0.x1 - $0.x2) < 0.8 }
        let horiz = segs.filter { abs($0.y1 - $0.y2) < 0.8 }
        for vert in verts {
            let ends = [(vert.x1, vert.y1), (vert.x2, vert.y2)]
            let attached = horiz.filter { line in
                ends.contains { near(($0.0, $0.1), (line.x1, line.y1)) || near(($0.0, $0.1), (line.x2, line.y2)) }
            }
            guard attached.count >= 2 else { continue }
            let ys = attached.map(\.y1)
            guard (ys.max() ?? 0) - (ys.min() ?? 0) > 2 else { continue }
            let spans = attached.map { (min($0.x1, $0.x2), max($0.x1, $0.x2)) }
            if spans[0].0 != spans[1].0 || spans[0].1 != spans[1].1 {
                return true
            }
        }
        return false
    }

    private static func childrenInsideParents(_ document: DiagramDocument) -> Bool {
        let layout = DiagramLayout.layout(document)
        let placed = Dictionary(uniqueKeysWithValues: layout.nodes.map { ($0.node.id, $0.box) })
        var saw = false
        for node in document.nodes {
            guard let parentId = node.parentId, let child = placed[node.id], let parent = placed[parentId] else {
                continue
            }
            saw = true
            if child.minX + 0.01 < parent.minX || child.maxX - 0.01 > parent.maxX
                || child.minY + 0.01 < parent.minY || child.maxY - 0.01 > parent.maxY {
                return false
            }
        }
        return saw
    }

    private static func hasComponentIcon(_ box: MathBox) -> Bool {
        let small = lines(box).filter { $0.length < 16 }
        return small.count >= 8
    }

    private static func circleCount(_ box: MathBox) -> Int {
        let short = lines(box).filter { $0.length < 6 }
        return short.count >= 8 ? 1 : 0
    }

    private static func hasSocket(_ box: MathBox) -> Bool {
        let arcs = lines(box).filter { $0.length < 6 }
        return arcs.count >= 4
    }

    private static func portOnBoundary(_ document: DiagramDocument) -> Bool {
        let layout = DiagramLayout.layout(document)
        guard let port = layout.nodes.first(where: { $0.node.shape == .port }),
              let parentId = port.node.parentId,
              let parent = layout.nodes.first(where: { $0.node.id == parentId }) else {
            return false
        }
        let box = port.box
        let p = parent.box
        let overlapsLeft = abs(box.minX - p.minX) < 0.2 || abs(box.maxX - p.minX) < 0.2
        let overlapsRight = abs(box.maxX - p.maxX) < 0.2 || abs(box.minX - p.maxX) < 0.2
        let overlapsTop = abs(box.maxY - p.maxY) < 0.2 || abs(box.minY - p.maxY) < 0.2
        let overlapsBottom = abs(box.minY - p.minY) < 0.2 || abs(box.maxY - p.minY) < 0.2
        return overlapsLeft || overlapsRight || overlapsTop || overlapsBottom
    }

    private static func hasRoundedRect(_ box: MathBox) -> Bool {
        let short = lines(box).filter { $0.length < 5 }
        let axis = lines(box).filter { abs($0.y1 - $0.y2) < 0.6 || abs($0.x1 - $0.x2) < 0.6 }
        return short.count >= 4 && axis.count >= 4
    }

    private static func hasActivation(_ box: MathBox) -> Bool {
        let verts = lines(box).filter { abs($0.x1 - $0.x2) < 0.8 && $0.length > 4 && !$0.dashed }
        return verts.count >= 2
    }
}
