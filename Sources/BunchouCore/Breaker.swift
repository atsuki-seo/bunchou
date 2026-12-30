public struct BoxItem: Sendable {
    public enum Kind: Sendable { case box, glue, penalty }
    public var kind: Kind
    public var width: Double = 0
    public var stretch: Double = 0
    public var shrink: Double = 0
    public var penalty: Double = 0
    public var flagged = false
    public var glyph: GlyphRun?
    public var height: Double = 0
    public var depth: Double = 0

    public init(kind: Kind, width: Double = 0, stretch: Double = 0, shrink: Double = 0, penalty: Double = 0, flagged: Bool = false, glyph: GlyphRun? = nil, height: Double = 0, depth: Double = 0) {
        self.kind = kind
        self.width = width
        self.stretch = stretch
        self.shrink = shrink
        self.penalty = penalty
        self.flagged = flagged
        self.glyph = glyph
        self.height = height
        self.depth = depth
    }
}

public struct GlyphRun: Sendable {
    public var text: String
    public var size: Double
    public var offsetEm: Double
    public var ruby: String?
    public var rubySize: Double
    public var rubySpan: Int
    public var kenten: Bool
    public var note: Bool
    public var rise: Double
    public var role: FontRole = .jpSerif
    public var color: (Double, Double, Double)? = nil
    public var math: MathBox? = nil
    public var warichuUpper: String? = nil
    public var warichuLower: String? = nil
    public var tatechuyoko: String? = nil
}

public struct LineBreak: Sendable {
    public var start: Int
    public var end: Int
    public var ratio: Double
    public var demerits: Double
}

public enum Breaker {
    public static let infinity = 10_000.0

    public static func badness(_ r: Double) -> Double {
        if r < -1 { return .infinity }
        let a = abs(r)
        return min(100 * a * a * a, 10_000)
    }

    public static func demerits(badness: Double, penalty: Double, linepenalty: Double = 10) -> Double {
        var d = (linepenalty + badness) * (linepenalty + badness)
        if penalty > 0 { d += penalty * penalty }
        else if penalty > -infinity { d -= penalty * penalty }
        return d
    }

    /// Knuth–Plass / TeX の active node 探索。
    public static func solve(_ items: [BoxItem], lineWidth: Double, tolerance: Double = 200, pretolerance: Double = 100) -> (breaks: [LineBreak], demerits: Double)? {
        if let a = knuthPlass(items, lineWidth: lineWidth, tolerance: pretolerance) { return a }
        if let a = knuthPlass(items, lineWidth: lineWidth, tolerance: tolerance) { return a }
        if let a = knuthPlass(items, lineWidth: lineWidth, tolerance: tolerance, emergency: 3 * 10) { return a }
        return knuthPlass(items, lineWidth: lineWidth, tolerance: 10_000, emergency: 3 * 10, acceptOverfull: true)
    }

    static func isLegal(_ items: [BoxItem], _ b: Int) -> Bool {
        switch items[b].kind {
        case .penalty: return items[b].penalty < infinity
        case .glue: return b > 0 && items[b - 1].kind == .box
        case .box: return false
        }
    }

    static func knuthPlass(_ items: [BoxItem], lineWidth: Double, tolerance: Double, emergency: Double = 0, acceptOverfull: Bool = false) -> (breaks: [LineBreak], demerits: Double)? {
        struct Node {
            var position: Int
            var start: Int
            var line: Int
            var fitness: Int
            var demerits: Double
            var previous: Int?
            var hyphenated: Bool
            var ratio: Double
        }
        var nodes = [Node(position: -1, start: 0, line: 0, fitness: 2, demerits: 0, previous: nil, hyphenated: false, ratio: 0)]
        var active = [0]
        var width = [Double](repeating: 0, count: items.count)
        var stretch = [Double](repeating: 0, count: items.count)
        var shrink = [Double](repeating: 0, count: items.count)
        var w = 0.0, st = 0.0, sh = 0.0
        for i in items.indices {
            w += items[i].width; st += items[i].stretch; sh += items[i].shrink
            width[i] = w; stretch[i] = st; shrink[i] = sh
        }

        func startAfter(_ b: Int) -> Int {
            var j = b + 1
            while j < items.count && items[j].kind != .box {
                if items[j].kind == .penalty && items[j].penalty <= -infinity { break }
                j += 1
            }
            return j
        }

        for b in items.indices where isLegal(items, b) || (items[b].kind == .penalty && items[b].penalty <= -infinity) {
            let forced = items[b].kind == .penalty && items[b].penalty <= -infinity
            let hyphenated = items[b].kind == .penalty && items[b].flagged
            var best: [String: (demerits: Double, from: Int, fitness: Int, line: Int, ratio: Double)] = [:]
            var still: [Int] = []
            for a in active {
                let s = nodes[a].start
                var natural = width[b] - (s > 0 ? width[s - 1] : 0)
                if items[b].kind == .penalty { natural += items[b].width }
                let stv = stretch[b] - (s > 0 ? stretch[s - 1] : 0) + emergency
                let shv = shrink[b] - (s > 0 ? shrink[s - 1] : 0)
                var r: Double
                if natural < lineWidth {
                    r = stv > 0 ? (lineWidth - natural) / stv : .infinity
                } else if natural > lineWidth {
                    r = shv > 0 ? (lineWidth - natural) / shv : -.infinity
                } else { r = 0 }
                let keep = r >= -1 || acceptOverfull
                if acceptOverfull && r < -1 { r = -1 }
                let bad = (acceptOverfull && r <= -1) ? 10_000 : badness(r)
                if r >= -1 && (bad <= tolerance || (forced && bad <= 10_000)) {
                    let p = items[b].kind == .penalty ? items[b].penalty : 0
                    var d = demerits(badness: bad, penalty: p)
                    if hyphenated && nodes[a].hyphenated { d += 10_000 }
                    if forced && nodes[a].hyphenated { d += 5_000 }
                    let fitness = r < -0.5 ? 3 : (r <= 0.5 ? 2 : (r <= 1 ? 1 : 0))
                    if abs(fitness - nodes[a].fitness) > 1 { d += 10_000 }
                    let total = nodes[a].demerits + d
                    let key = "\(fitness)-\(nodes[a].line + 1)"
                    if total < (best[key]?.demerits ?? .infinity) {
                        best[key] = (total, a, fitness, nodes[a].line + 1, r)
                    }
                }
                if keep && !forced { still.append(a) }
            }
            active = still
            for (_, c) in best {
                nodes.append(Node(position: b, start: startAfter(b), line: c.line, fitness: c.fitness, demerits: c.demerits, previous: c.from, hyphenated: hyphenated, ratio: c.ratio))
                active.append(nodes.count - 1)
            }
            if active.isEmpty { return nil }
        }
        let finals = active.filter { nodes[$0].position == items.count - 1 }
        guard let best = finals.min(by: { nodes[$0].demerits < nodes[$1].demerits }) else { return nil }
        var chain: [Int] = []
        var cur: Int? = best
        while let c = cur {
            chain.append(c)
            cur = nodes[c].previous
        }
        chain.reverse()
        var breaks: [LineBreak] = []
        for i in 1..<chain.count {
            let prev = nodes[chain[i - 1]]
            let node = nodes[chain[i]]
            breaks.append(LineBreak(start: prev.start, end: node.position, ratio: node.ratio, demerits: node.demerits))
        }
        return (breaks, nodes[best].demerits)
    }
}
