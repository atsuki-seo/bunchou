import Foundation
import Testing
@testable import BunchouCore

@Test func corpusLoweringBBoxes() throws {
    let repoRoot = corpusRoot()
    PicturePlotResources.dataRoot = repoRoot.appendingPathComponent("fixtures/tikz-corpus")
    defer { PicturePlotResources.dataRoot = nil }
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
            Issue.record("\(caseDef.id): \(error)")
            continue
        }
        let pdf = repoRoot
            .appendingPathComponent("fixtures/tikz-corpus/reference-pdf")
            .appendingPathComponent("\(caseDef.id).pdf")
        let page = try pageSizeCentimeters(pdf)
        #expect(abs(bbox.width - page.width) <= 0.20, "\(caseDef.id)")
        #expect(abs(bbox.height - page.height) <= 0.20, "\(caseDef.id)")
    }
}

@Test func minimumSizeNodeBoxIsOneCentimeter() {
    let spec = NodeSpec(
        at: .cartesian(x: 0, y: 0, unit: .centimeter),
        text: "A",
        minimumSizeCm: 1,
        draw: true
    )
    let box = PictureNodeMetrics.box(for: spec)
    #expect(abs(box.width - 1) <= 0.001)
    #expect(abs(box.height - 1) <= 0.001)
}

@Test func positioningVerticalBBoxCentimeters() throws {
    let src = """
    \\node[minimum size=1cm, draw] (a) at (0,0) {A};
    \\node[minimum size=1cm, draw, above=of a] (b) {B};
    """
    let pic = try PictureParse.parsePictureSource(src)
    guard case .node(let bSpec) = pic.body[1] else {
        Issue.record("expected second node")
        return
    }
    #expect(abs((bSpec.relativePlacement?.distanceCm ?? -1) - 1.0) <= 0.001)
    #expect(pic.body.count == 2)
    let bbox = try PictureMeasure.bboxCentimeters(for: src)
    #expect(abs(bbox.maxY - 2.5) <= 0.05)
    #expect(abs(bbox.minY - (-0.5)) <= 0.05)
}

@Test func parseRelativePlacementDistance() throws {
    let pic = try PictureParse.parsePictureSource(
        "\\node[minimum size=1cm, draw, above=of a] (b) {B};"
    )
    guard case .node(let spec) = pic.body[0] else {
        Issue.record("expected node")
        return
    }
    #expect(abs((spec.relativePlacement?.distanceCm ?? -1) - 1.0) <= 0.001)
    #expect(spec.relativePlacement?.ofNode == "a")
}

@Test func parseMetaPatternOption() throws {
    let src = "\\pattern[pattern={Hatch},pattern color=blue] (0,0) rectangle (2,1);"
    let pic = try PictureParse.parsePictureSource(src)
    guard case .path(let p) = pic.body[0] else {
        Issue.record("expected path")
        return
    }
    #expect(p.action == .pattern)
    guard let spec = p.pattern else {
        Issue.record("expected pattern spec")
        return
    }
    #expect(spec.patternName == "Hatch")
    let tile = spec.resolveTile()
    #expect(tile.strokes.count == 2)
    #expect(abs(tile.xStep - PatternTileCatalog.defaultMetaDistanceCm) <= 1e-6)
    #expect(spec.color == RGBColor(r: 0, g: 0, b: 1))

    let src2 =
        "\\pattern[pattern={Lines[distance=6pt,angle=21,line width=2pt]},pattern color=red] (0,0) rectangle (1,1);"
    let pic2 = try PictureParse.parsePictureSource(src2)
    guard case .path(let p2) = pic2.body[0], let spec2 = p2.pattern else {
        Issue.record("expected lines meta pattern")
        return
    }
    #expect(spec2.options["angle"] == "21")
    let tile2 = spec2.resolveTile()
    #expect(abs(tile2.angleDegrees - 21) <= 1e-6)
    #expect(abs(tile2.lineWidth - 2 * 2.54 / 72) <= 1e-6)
}

@Test func parseDecorationOptions() throws {
    let src = "\\draw [decorate,decoration={snake,amplitude=.4mm,segment length=2mm}] (0,0) -- (3,0);"
    let pic = try PictureParse.parsePictureSource(src)
    guard case .path(let p) = pic.body[0] else {
        Issue.record("expected path")
        return
    }
    #expect(p.applyDecoration)
    guard case .snake(let amp, let seg) = p.decoration else {
        Issue.record("expected snake \(String(describing: p.decoration))")
        return
    }
    #expect(abs(amp - 0.04) <= 0.001)
    #expect(abs(seg - 0.2) <= 0.001)
}

@Test func parseDrawSimple() throws {
    let pic = try PictureParse.parsePictureSource("\\draw (0,0) -- (2,1);")
    #expect(pic.body.count == 1)
    if case .path(let p) = pic.body[0] {
        #expect(p.segments.count == 2)
    } else {
        Issue.record("expected path")
    }
}

@Test func tikzsetNamedStyleDashesLaterPath() throws {
    let styled = try PictureParse.parsePictureSource(
        "\\tikzset{linestyle/.style={dashed}}\n\\draw[linestyle] (0,0) -- (2,0);"
    )
    let styledDashed = PictureLower.lower(styled).commands.contains { command in
        if case .strokePolyline(_, _, let dashed) = command { return dashed }
        return false
    }
    #expect(styledDashed)
    let solid = try PictureParse.parsePictureSource("\\draw (0,0) -- (2,0);")
    let solidDashed = PictureLower.lower(solid).commands.contains { command in
        if case .strokePolyline(_, _, let dashed) = command { return dashed }
        return false
    }
    #expect(!solidDashed)
}

@Test func hooksArrowDrawsStartHooksAndEndTip() throws {
    let pic = try PictureParse.parsePictureSource("\\draw[hooks->] (0,0) -- (2,0);")
    let heads = PictureLower.lower(pic).commands.compactMap { command -> ArrowTipKind? in
        if case .arrowHead(_, _, let kind, _) = command { return kind }
        return nil
    }
    #expect(heads.count == 2)
    #expect(heads.contains(.hooks))
    let plain = try PictureParse.parsePictureSource("\\draw (0,0) -- (2,0);")
    let plainHeads = PictureLower.lower(plain).commands.contains { command in
        if case .arrowHead = command { return true }
        return false
    }
    #expect(!plainHeads)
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

private func pageSizeCentimeters(_ pdf: URL) throws -> (width: Double, height: Double) {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/pdfinfo")
    proc.arguments = [pdf.path]
    let pipe = Pipe()
    proc.standardOutput = pipe
    proc.standardError = Pipe()
    try proc.run()
    proc.waitUntilExit()
    let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    for line in text.split(separator: "\n") where line.hasPrefix("Page size:") {
        let parts = line.split(separator: " ")
        guard parts.count >= 5, let w = Double(parts[2]), let h = Double(parts[4]) else { continue }
        return (w * 2.54 / 72.0, h * 2.54 / 72.0)
    }
    throw NSError(domain: "TikZCorpusTests", code: 2, userInfo: [NSLocalizedDescriptionKey: "no page size for \(pdf.lastPathComponent)"])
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
