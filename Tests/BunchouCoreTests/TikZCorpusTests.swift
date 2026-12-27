import XCTest
@testable import BunchouCore

final class TikZCorpusTests: XCTestCase {
    func testCorpusLoweringBBoxes() throws {
        let repoRoot = corpusRoot()
        let manifest = try loadManifest(at: repoRoot)
        for caseDef in manifest.cases where caseDef.enabled {
            let bbox: DrawingBBox
            do {
                if let math = caseDef.mathSource, !math.isEmpty {
                    bbox = try bboxFromMathDiagram(math)
                } else {
                    bbox = try PictureMeasure.bboxCentimeters(for: caseDef.pictureSource)
                }
            } catch {
                XCTFail("\(caseDef.id): \(error)")
                continue
            }
            let expected = DrawingBBox(
                minX: caseDef.metrics.bboxCm.minX,
                minY: caseDef.metrics.bboxCm.minY,
                maxX: caseDef.metrics.bboxCm.maxX,
                maxY: caseDef.metrics.bboxCm.maxY
            )
            XCTAssertTrue(
                PictureMeasure.bboxMatches(bbox, expected: expected, tolerancePt: manifest.bboxTolerancePt),
                caseDef.id
            )
        }
    }

    func testParseDrawSimple() throws {
        let pic = try PictureParse.parsePictureSource("\\draw (0,0) -- (2,1);")
        XCTAssertEqual(pic.body.count, 1)
        if case .path(let p) = pic.body[0] {
            XCTAssertEqual(p.segments.count, 2)
        } else {
            XCTFail("expected path")
        }
    }

    private func bboxFromMathDiagram(_ source: String) throws -> DrawingBBox {
        let nodes = try MathParse.parse(source)
        guard let spec = nodes.compactMap({ node -> DiagramSpec? in
            if case .diagram(let s) = node { return s }
            return nil
        }).first else {
            throw NSError(domain: "TikZCorpusTests", code: 1)
        }
        let picture = DiagramAdapter.diagramSpecToPicture(spec)
        return PictureLower.lower(picture).bbox
    }

    private func corpusRoot() -> URL {
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let candidate = cwd.appendingPathComponent("fixtures/tikz-corpus/manifest.json")
        if FileManager.default.fileExists(atPath: candidate.path) {
            return cwd
        }
        let source = URL(fileURLWithPath: #filePath)
        return source.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private struct Manifest: Decodable {
        var bboxTolerancePt: Double
        var cases: [CaseDef]

        enum CodingKeys: String, CodingKey {
            case bboxTolerancePt = "bbox_tolerance_pt"
            case cases
        }
    }

    private struct CaseDef: Decodable {
        var id: String
        var pictureSource: String
        var mathSource: String?
        var metrics: Metrics
        var enabled: Bool

        enum CodingKeys: String, CodingKey {
            case id
            case pictureSource = "picture_source"
            case mathSource = "math_source"
            case metrics
            case enabled
        }
    }

    private struct Metrics: Decodable {
        var bboxCm: BboxCm

        enum CodingKeys: String, CodingKey {
            case bboxCm = "bbox_cm"
        }
    }

    private struct BboxCm: Decodable {
        var minX: Double
        var minY: Double
        var maxX: Double
        var maxY: Double

        enum CodingKeys: String, CodingKey {
            case minX = "min_x"
            case minY = "min_y"
            case maxX = "max_x"
            case maxY = "max_y"
        }
    }

    private func loadManifest(at repoRoot: URL) throws -> Manifest {
        let url = repoRoot.appendingPathComponent("fixtures/tikz-corpus/manifest.json")
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Manifest.self, from: data)
    }
}