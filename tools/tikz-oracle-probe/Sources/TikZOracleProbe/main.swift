import Foundation
@testable import BunchouCore

struct CaseDef: Decodable {
    var id: String
    var picture_source: String?
    var math_source: String?
    var enabled: Bool?
}
struct Manifest: Decodable {
    var cases: [CaseDef]
}

func bboxFromMathDiagram(_ source: String) throws -> DrawingBBox {
    let nodes = try MathParse.parse(source)
    guard let spec = nodes.compactMap({ node -> DiagramSpec? in
        if case .diagram(let s) = node { return s }
        return nil
    }).first else {
        throw PictureParseError.unexpected("math_source has no diagram")
    }
    let picture = DiagramAdapter.diagramSpecToPicture(spec)
    return PictureLower.lower(picture).bbox
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let manifestURL = root.appendingPathComponent("fixtures/tikz-corpus/manifest.json")
let data = try Data(contentsOf: manifestURL)
let manifest = try JSONDecoder().decode(Manifest.self, from: data)
PicturePlotResources.dataRoot = root.appendingPathComponent("fixtures/tikz-corpus")

var rows: [[String: Any]] = []
for c in manifest.cases where c.enabled ?? true {
    var row: [String: Any] = ["id": c.id]
    do {
        let bbox: DrawingBBox
        if let pic = c.picture_source, !pic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bbox = try PictureMeasure.bboxCentimeters(for: pic)
        } else if let math = c.math_source, !math.isEmpty {
            bbox = try bboxFromMathDiagram(math)
        } else {
            bbox = try PictureMeasure.bboxCentimeters(for: "")
        }
        row["min_x"] = bbox.minX
        row["min_y"] = bbox.minY
        row["max_x"] = bbox.maxX
        row["max_y"] = bbox.maxY
        row["width"] = bbox.maxX - bbox.minX
        row["height"] = bbox.maxY - bbox.minY
    } catch {
        row["error"] = String(describing: error)
    }
    rows.append(row)
}
let out = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
FileHandle.standardOutput.write(out)
print()
