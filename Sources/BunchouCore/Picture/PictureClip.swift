import Foundation

struct ClipRect: Equatable {
    var minX: Double
    var minY: Double
    var maxX: Double
    var maxY: Double

    static func fromPoints(_ pts: [PointCM]) -> ClipRect? {
        guard !pts.isEmpty else { return nil }
        var r = ClipRect(minX: .infinity, minY: .infinity, maxX: -.infinity, maxY: -.infinity)
        for p in pts {
            r.minX = min(r.minX, p.x)
            r.minY = min(r.minY, p.y)
            r.maxX = max(r.maxX, p.x)
            r.maxY = max(r.maxY, p.y)
        }
        guard r.minX.isFinite else { return nil }
        return r
    }

    func intersect(_ other: ClipRect) -> ClipRect {
        ClipRect(
            minX: max(minX, other.minX),
            minY: max(minY, other.minY),
            maxX: min(maxX, other.maxX),
            maxY: min(maxY, other.maxY)
        )
    }

    func contains(_ p: PointCM) -> Bool {
        p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY
    }
}

enum PictureClip {
    static func effectiveRect(stack: [ClipRect]) -> ClipRect? {
        guard var r = stack.first else { return nil }
        for extra in stack.dropFirst() {
            r = r.intersect(extra)
            if r.minX > r.maxX || r.minY > r.maxY { return nil }
        }
        return r
    }

    static func clipPolyline(_ pts: [PointCM], to rect: ClipRect) -> [[PointCM]] {
        guard pts.count >= 2 else { return [] }
        var runs: [[PointCM]] = []
        var current: [PointCM] = []
        for i in 1..<pts.count {
            let a = pts[i - 1]
            let b = pts[i]
            if let seg = clipSegment(a, b, rect) {
                if current.isEmpty || distance(current.last!, seg.0) > 1e-9 {
                    current.append(seg.0)
                }
                current.append(seg.1)
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if current.count >= 2 { runs.append(current) }
        return runs
    }

    static func clipPolygon(_ pts: [PointCM], to rect: ClipRect) -> [PointCM] {
        guard pts.count >= 3 else { return [] }
        var poly = pts
        if let first = poly.first, poly.last != first { poly.append(first) }
        poly = sutherlandHodgman(poly, against: rect, edge: .left)
        poly = sutherlandHodgman(poly, against: rect, edge: .right)
        poly = sutherlandHodgman(poly, against: rect, edge: .bottom)
        poly = sutherlandHodgman(poly, against: rect, edge: .top)
        return poly
    }

    private enum Edge { case left, right, bottom, top }

    private static func sutherlandHodgman(_ input: [PointCM], against rect: ClipRect, edge: Edge) -> [PointCM] {
        guard input.count >= 2 else { return [] }
        var output: [PointCM] = []
        var prev = input[input.count - 1]
        for curr in input {
            let pIn = inside(curr, rect, edge)
            let qIn = inside(prev, rect, edge)
            if pIn {
                if !qIn, let inter = intersectEdge(prev, curr, rect, edge) {
                    output.append(inter)
                }
                output.append(curr)
            } else if qIn, let inter = intersectEdge(prev, curr, rect, edge) {
                output.append(inter)
            }
            prev = curr
        }
        return output
    }

    private static func inside(_ p: PointCM, _ rect: ClipRect, _ edge: Edge) -> Bool {
        switch edge {
        case .left: return p.x >= rect.minX
        case .right: return p.x <= rect.maxX
        case .bottom: return p.y >= rect.minY
        case .top: return p.y <= rect.maxY
        }
    }

    private static func intersectEdge(_ a: PointCM, _ b: PointCM, _ rect: ClipRect, _ edge: Edge) -> PointCM? {
        let dx = b.x - a.x
        let dy = b.y - a.y
        switch edge {
        case .left:
            guard abs(dx) > 1e-12 else { return nil }
            let t = (rect.minX - a.x) / dx
            guard t >= 0, t <= 1 else { return nil }
            return PointCM(x: rect.minX, y: a.y + t * dy)
        case .right:
            guard abs(dx) > 1e-12 else { return nil }
            let t = (rect.maxX - a.x) / dx
            guard t >= 0, t <= 1 else { return nil }
            return PointCM(x: rect.maxX, y: a.y + t * dy)
        case .bottom:
            guard abs(dy) > 1e-12 else { return nil }
            let t = (rect.minY - a.y) / dy
            guard t >= 0, t <= 1 else { return nil }
            return PointCM(x: a.x + t * dx, y: rect.minY)
        case .top:
            guard abs(dy) > 1e-12 else { return nil }
            let t = (rect.maxY - a.y) / dy
            guard t >= 0, t <= 1 else { return nil }
            return PointCM(x: a.x + t * dx, y: rect.maxY)
        }
    }

    private static func clipSegment(_ a: PointCM, _ b: PointCM, _ rect: ClipRect) -> (PointCM, PointCM)? {
        var x0 = a.x, y0 = a.y, x1 = b.x, y1 = b.y
        var outcode0 = outCode(x0, y0, rect)
        var outcode1 = outCode(x1, y1, rect)
        while true {
            if (outcode0 | outcode1) == 0 {
                return (PointCM(x: x0, y: y0), PointCM(x: x1, y: y1))
            }
            if (outcode0 & outcode1) != 0 { return nil }
            let out = outcode0 != 0 ? outcode0 : outcode1
            var x = 0.0, y = 0.0
            if (out & 1) != 0 {
                x = x0 + (x1 - x0) * (rect.minY - y0) / (y1 - y0)
                y = rect.minY
            } else if (out & 2) != 0 {
                x = x0 + (x1 - x0) * (rect.maxY - y0) / (y1 - y0)
                y = rect.maxY
            } else if (out & 4) != 0 {
                y = y0 + (y1 - y0) * (rect.minX - x0) / (x1 - x0)
                x = rect.minX
            } else {
                y = y0 + (y1 - y0) * (rect.maxX - x0) / (x1 - x0)
                x = rect.maxX
            }
            if out == outcode0 {
                x0 = x; y0 = y
                outcode0 = outCode(x0, y0, rect)
            } else {
                x1 = x; y1 = y
                outcode1 = outCode(x1, y1, rect)
            }
        }
    }

    private static func outCode(_ x: Double, _ y: Double, _ rect: ClipRect) -> Int {
        var code = 0
        if y < rect.minY { code |= 1 }
        if y > rect.maxY { code |= 2 }
        if x < rect.minX { code |= 4 }
        if x > rect.maxX { code |= 8 }
        return code
    }

    private static func distance(_ a: PointCM, _ b: PointCM) -> Double {
        hypot(a.x - b.x, a.y - b.y)
    }
}