import Foundation

enum PictureMatrix {
    static let columnSepCm = 1.2
    static let rowSepCm = 0.9

    static func lower(_ spec: MatrixOfNodesSpec, transform: Affine2D, into commands: inout [DrawingCommand], bbox: inout DrawingBBox) {
        let rows = spec.rows.count
        let cols = spec.rows.map(\.count).max() ?? 0
        guard rows > 0, cols > 0 else { return }
        var colW = Array(repeating: 0.0, count: cols)
        var rowH = Array(repeating: 0.0, count: rows)
        for r in 0..<rows {
            for c in 0..<spec.rows[r].count {
                let m = PictureNodeMetrics.box(for: spec.rows[r][c])
                colW[c] = max(colW[c], m.width)
                rowH[r] = max(rowH[r], m.height)
            }
        }
        for c in 0..<cols {
            colW[c] = max(colW[c], 0.35) + columnSepCm
        }
        for r in 0..<rows {
            rowH[r] = max(rowH[r], 0.4) + rowSepCm
        }
        let totalW = colW.reduce(0, +)
        let totalH = rowH.reduce(0, +)
        for r in 0..<rows {
            let y = totalH - rowH.prefix(r + 1).reduce(0, +) + rowH[r] / 2
            for c in 0..<spec.rows[r].count {
                let text = spec.rows[r][c]
                let x = colW.prefix(c).reduce(0, +) + colW[c] / 2
                let center = transform.apply(PointCM(x: x, y: y))
                let m = PictureNodeMetrics.box(for: text)
                PictureNodeMetrics.includeNodeBBox(at: center, text: text, into: &bbox)
                commands.append(.textNode(at: center, text: text, widthCm: m.width, heightCm: m.height))
            }
        }
        bbox.include(x: 0, y: 0)
        bbox.include(x: totalW, y: totalH)
    }
}