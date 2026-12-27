import Foundation

enum DiagramAdapter {
    static func diagramSpecToPicture(_ spec: DiagramSpec) -> PicturePicture {
        let rows = spec.rows.map { row in row.map { cell in stringifyNoads(cell.body) } }
        let elements: [PictureElement] = [.matrix(MatrixOfNodesSpec(rows: rows))]
        for path in spec.paths {
            let from = "(\(path.fromCol),\(path.fromRow))"
            let to = "(\(path.toCol),\(path.toRow))"
            _ = from
            _ = to
        }
        return PicturePicture(body: elements)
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