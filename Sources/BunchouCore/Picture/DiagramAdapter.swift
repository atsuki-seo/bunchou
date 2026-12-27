import Foundation

enum DiagramAdapter {
    static func diagramSpecToPicture(_ spec: DiagramSpec) -> PicturePicture {
        let rows = spec.rows.map { row in row.map { cell in stringifyNoads(cell.body) } }
        let matrix = MatrixOfNodesSpec(rows: rows)
        var elements: [PictureElement] = [.matrix(matrix)]
        guard let grid = PictureMatrix.layout(for: matrix) else {
            return PicturePicture(body: elements)
        }
        for path in spec.paths {
            guard let a = grid.center(row: path.fromRow, col: path.fromCol),
                  let b = grid.center(row: path.toRow, col: path.toCol) else { continue }
            elements.append(pathBetween(from: a, to: b, arrowEnd: .default, dashed: path.dashed))
        }
        for (r, row) in spec.rows.enumerated() {
            for (c, cell) in row.enumerated() {
                guard let from = grid.center(row: r, col: c) else { continue }
                for arrow in cell.arrows {
                    guard let n = grid.neighbor(row: r, col: c, direction: arrow.direction),
                          let to = grid.center(row: n.0, col: n.1) else { continue }
                    elements.append(pathBetween(from: from, to: to, arrowEnd: .default, dashed: arrow.dashed))
                }
            }
        }
        return PicturePicture(body: elements)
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