import Foundation

enum PictureMatrix {
    static let columnSepCm = 0.24
    static let rowSepCm = 0.24

    struct GridLayout: Sendable {
        var colW: [Double]
        var rowH: [Double]
        var totalW: Double
        var totalH: Double
        var rows: Int
        var cols: Int
        var colSep: Double
        var rowSep: Double

        func center(row: Int, col: Int) -> PointCM? {
            guard row >= 0, row < rows, col >= 0, col < cols else { return nil }
            let x = colW.prefix(col).reduce(0, +) + colSep * Double(col) + colW[col] / 2
            let y = totalH - (rowH.prefix(row + 1).reduce(0, +) + rowSep * Double(row)) + rowH[row] / 2
            return PointCM(x: x, y: y)
        }

        func cellSize(row: Int, col: Int) -> (width: Double, height: Double)? {
            guard row >= 0, row < rows, col >= 0, col < cols else { return nil }
            return (colW[col], rowH[row])
        }

        func neighbor(row: Int, col: Int, direction: String) -> (Int, Int)? {
            switch direction {
            case "r": return (row, col + 1)
            case "l": return (row, col - 1)
            case "d": return (row + 1, col)
            case "u": return (row - 1, col)
            default: return nil
            }
        }
    }

    static func layout(for matrix: MatrixOfNodesSpec) -> GridLayout? {
        let rowCount = matrix.rows.count
        let colCount = matrix.rows.map(\.count).max() ?? 0
        guard rowCount > 0, colCount > 0 else { return nil }
        var colW = Array(repeating: 0.0, count: colCount)
        var rowH = Array(repeating: 0.0, count: rowCount)
        for r in 0..<rowCount {
            for c in 0..<matrix.rows[r].count {
                let m = PictureNodeMetrics.box(for: NodeSpec(
                    at: .cartesian(x: 0, y: 0, unit: .centimeter),
                    text: matrix.rows[r][c],
                    innerSepCm: matrix.matrixOfNodes ? PictureNodeMetrics.defaultInnerSepCm : 0.0001
                ))
                colW[c] = max(colW[c], m.width)
                rowH[r] = max(rowH[r], m.height)
            }
        }
        let defaultSep = matrix.matrixOfNodes ? 0.33 : columnSepCm
        let colSep = matrix.columnSepCm ?? defaultSep
        let rowSep = matrix.rowSepCm ?? (matrix.matrixOfNodes ? 0.33 : rowSepCm)
        for c in 0..<colCount {
            colW[c] = max(colW[c], matrix.matrixOfNodes ? 0.45 : 0.22)
        }
        for r in 0..<rowCount {
            rowH[r] = max(rowH[r], matrix.matrixOfNodes ? 0.45 : 0.22)
        }
        let totalW = colW.reduce(0, +) + colSep * Double(max(0, colCount - 1))
        let totalH = rowH.reduce(0, +) + rowSep * Double(max(0, rowCount - 1))
        return GridLayout(
            colW: colW,
            rowH: rowH,
            totalW: totalW,
            totalH: totalH,
            rows: rowCount,
            cols: colCount,
            colSep: colSep,
            rowSep: rowSep
        )
    }

    static func lower(_ spec: MatrixOfNodesSpec, transform: Affine2D, into commands: inout [DrawingCommand], bbox: inout DrawingBBox) {
        guard let grid = layout(for: spec) else { return }
        for r in 0..<grid.rows {
            for c in 0..<spec.rows[r].count {
                let text = spec.rows[r][c]
                guard let p = grid.center(row: r, col: c) else { continue }
                let center = transform.apply(p)
                let m = PictureNodeMetrics.box(for: NodeSpec(
                    at: .cartesian(x: 0, y: 0, unit: .centimeter),
                    text: text,
                    innerSepCm: 0.0001
                ))
                PictureNodeMetrics.includeNodeBBox(
                    at: center,
                    spec: NodeSpec(at: .cartesian(x: 0, y: 0, unit: .centimeter), text: text, innerSepCm: 0.0001),
                    into: &bbox
                )
                commands.append(.textNode(at: center, text: text, widthCm: m.width, heightCm: m.height, align: .center))
            }
        }
        bbox.include(x: 0, y: 0)
        bbox.include(x: grid.totalW, y: grid.totalH)
    }
}