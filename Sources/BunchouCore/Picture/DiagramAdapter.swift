import Foundation

enum DiagramAdapter {
    static func diagramSpecToPicture(_ spec: DiagramSpec) -> PicturePicture {
        let rows = spec.rows.map { row in row.map { cell in stringifyNoads(cell.body) } }
        let emCm = 10.0 * 2.54 / 72.0
        let matrix = MatrixOfNodesSpec(rows: rows, columnSepCm: 3.45 * emCm, rowSepCm: 2.35 * emCm, matrixOfNodes: true)
        var elements: [PictureElement] = [.matrix(matrix)]
        guard let grid = PictureMatrix.layout(for: matrix) else {
            return PicturePicture(body: elements)
        }
        for path in spec.paths {
            guard let a = grid.center(row: path.fromRow, col: path.fromCol),
                  let b = grid.center(row: path.toRow, col: path.toCol),
                  let aSize = grid.cellSize(row: path.fromRow, col: path.fromCol),
                  let bSize = grid.cellSize(row: path.toRow, col: path.toCol) else { continue }
            appendArrow(from: a, to: b, fromSize: (aSize.width, aSize.height), toSize: (bSize.width, bSize.height), label: [], dashed: path.dashed, into: &elements)
        }
        for (r, row) in spec.rows.enumerated() {
            for (c, cell) in row.enumerated() {
                guard let from = grid.center(row: r, col: c) else { continue }
                for arrow in cell.arrows {
                    guard let n = grid.neighbor(row: r, col: c, direction: arrow.direction),
                          let to = grid.center(row: n.0, col: n.1) else { continue }
                    guard let fromSize = grid.cellSize(row: r, col: c),
                          let toSize = grid.cellSize(row: n.0, col: n.1) else { continue }
                    appendArrow(
                        from: from,
                        to: to,
                        fromSize: (fromSize.width, fromSize.height),
                        toSize: (toSize.width, toSize.height),
                        label: arrow.label,
                        dashed: arrow.dashed,
                        into: &elements
                    )
                }
            }
        }
        return PicturePicture(body: elements)
    }

    private static func appendArrow(
        from: PointCM,
        to: PointCM,
        fromSize: (Double, Double),
        toSize: (Double, Double),
        label: [Noad],
        dashed: Bool,
        into elements: inout [PictureElement]
    ) {
        let start = PictureNodeMetrics.borderPoint(center: from, width: fromSize.0, height: fromSize.1, shape: .rectangle, toward: to)
        let end = PictureNodeMetrics.borderPoint(center: to, width: toSize.0, height: toSize.1, shape: .rectangle, toward: from)
        elements.append(pathBetween(from: start, to: end, arrowEnd: .default, dashed: dashed))
        let text = stringifyNoads(label)
        guard !text.isEmpty else { return }
        let mx = (start.x + end.x) / 2
        let my = (start.y + end.y) / 2
        let dx = end.x - start.x
        let dy = end.y - start.y
        let len = max((dx * dx + dy * dy).squareRoot(), 0.01)
        let metrics = LabelMeasure.metrics(for: text)
        let nx = -dy / len
        let ny = dx / len
        let offset = abs(nx) * metrics.widthCm / 2 + abs(ny) * metrics.heightCm / 2 + 0.10
        let lx = mx + nx * offset
        let ly = my + ny * offset
        elements.append(.node(NodeSpec(
            at: .cartesian(x: lx, y: ly, unit: .centimeter),
            text: text,
            draw: false,
            fill: false
        )))
    }

    private static func pathBetween(from: PointCM, to: PointCM, arrowEnd: ArrowTipKind?, dashed: Bool) -> PictureElement {
        let start = Coordinate.cartesian(x: from.x, y: from.y, unit: .centimeter)
        let end = Coordinate.cartesian(x: to.x, y: to.y, unit: .centimeter)
        return .path(PathSpec(
            action: .draw,
            segments: [.move(start), .line(end)],
            arrowEnd: arrowEnd,
            dashed: dashed
        ))
    }

    private static func stringifyNoads(_ nodes: [Noad]) -> String {
        nodes.compactMap { node -> String? in
            switch node {
            case .atom(let a): return a.text
            default: return nil
            }
        }.joined()
    }
}