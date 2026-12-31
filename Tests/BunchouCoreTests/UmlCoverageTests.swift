import Foundation
import Testing
@testable import BunchouCore

private struct UmlMatrixFile: Decodable {
    var items: [UmlMatrixItem]
}

private struct UmlMatrixItem: Decodable {
    var id: String
    var test_id: String
    var status: String
    var skip_reason: String?
    var oracle: [String]
}

@Test func umlFigureKeepsColonLinesInDiagramBody() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(body: """
    ```bunchou-figure
    uml:
    class
    class Order {
      +id: String
      +place()
    }
    caption: class
    ```

    ```bunchou-figure
    uml:
    object
    order1 : Order
    caption: object
    ```

    ```bunchou-figure
    uml:
    timing
    signal Clock
      0: low
      10: high
    caption: timing
    ```
    """)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let figures = ms.blocks.compactMap { block -> FigureBlock? in
        if case .figure(let fig) = block { return fig }
        return nil
    }
    #expect(figures.count == 3)
    #expect(figures[0].umlSource?.contains("+id: String") == true)
    #expect(figures[1].umlSource?.contains("order1 : Order") == true)
    #expect(figures[2].umlSource?.contains("0: low") == true)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw ParseError.message("fonts missing")
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let glyphs = layout.pages.flatMap(\.glyphs).filter { !$0.invisible }.map(\.text).joined()
    #expect(glyphs.contains("+id:"))
    #expect(glyphs.contains("String"))
    #expect(glyphs.contains("order1"))
    #expect(glyphs.contains("Order"))
    #expect(glyphs.contains("Clock"))
}

@Test func umlOraclesRejectWrongNotation() throws {
    let classDoc = try UmlParse.parse("class\nclass Order\n")
    let classBox = try DiagramPaint.mathBox(document: classDoc)
    #expect(!UmlCoverageOracle.evaluate("package-tab", box: classBox, document: classDoc))
    #expect(!UmlCoverageOracle.evaluate("waveform", box: classBox, document: classDoc))
    #expect(!UmlCoverageOracle.evaluate("cube-node", box: classBox, document: classDoc))
    #expect(!UmlCoverageOracle.evaluate("open-arrow-tip", box: classBox, document: classDoc))
    let assoc = try UmlParse.parse("class\nclass Order\nclass Line\nOrder -- Line\n")
    let assocBox = try DiagramPaint.mathBox(document: assoc)
    #expect(!UmlCoverageOracle.evaluate("hollow-diamond", box: assocBox, document: assoc))
    #expect(!UmlCoverageOracle.evaluate("filled-diamond", box: assocBox, document: assoc))
}

@Test func umlHollowMarksRejectFilledPaint() throws {
    let filledTriangle = try UmlParse.parse("profile\nstereotype Entity\nclass Order\nEntity --|> Order : extension\n")
    let filledTriangleBox = try DiagramPaint.mathBox(document: filledTriangle)
    #expect(UmlCoverageOracle.evaluate("filled-triangle-tip", box: filledTriangleBox, document: filledTriangle))
    #expect(!UmlCoverageOracle.evaluate("hollow-triangle-tip", box: filledTriangleBox, document: filledTriangle))
    let filledDiamond = try UmlParse.parse("class\nclass Order\nclass Line\nOrder *-- Line\n")
    let filledDiamondBox = try DiagramPaint.mathBox(document: filledDiamond)
    #expect(UmlCoverageOracle.evaluate("filled-diamond", box: filledDiamondBox, document: filledDiamond))
    #expect(!UmlCoverageOracle.evaluate("hollow-diamond", box: filledDiamondBox, document: filledDiamond))
    let hollowTriangle = try UmlParse.parse("class\nclass Order\nclass Document\nOrder --|> Document\n")
    let hollowTriangleBox = try DiagramPaint.mathBox(document: hollowTriangle)
    #expect(UmlCoverageOracle.evaluate("hollow-triangle-tip", box: hollowTriangleBox, document: hollowTriangle))
    let hollowDiamond = try UmlParse.parse("class\nclass Order\nclass Line\nOrder o-- Line\n")
    let hollowDiamondBox = try DiagramPaint.mathBox(document: hollowDiamond)
    #expect(UmlCoverageOracle.evaluate("hollow-diamond", box: hollowDiamondBox, document: hollowDiamond))
}

@Test func umlCoverageMatrixRowsMatchLiveOracles() throws {
    let root = umlRepoRoot()
    let matrix = try JSONDecoder().decode(
        UmlMatrixFile.self,
        from: Data(contentsOf: root.appendingPathComponent("docs/uml-coverage-matrix.json"))
    )
    let expected = try JSONSerialization.jsonObject(
        with: Data(contentsOf: root.appendingPathComponent("fixtures/uml-corpus/expected.json"))
    ) as? [String: [String: Any]] ?? [:]

    var failures: [String] = []
    for item in matrix.items {
        if item.status == "意図的スキップ" {
            #expect(item.skip_reason != nil && !(item.skip_reason ?? "").isEmpty, "\(item.id) skip needs a reason")
            continue
        }
        guard let spec = expected[item.test_id] else {
            failures.append("\(item.id) missing expected oracle for \(item.test_id)")
            continue
        }
        do {
            try runUmlOracle(item: item, spec: spec, root: root)
        } catch {
            failures.append("\(item.id) \(item.test_id): \(error)")
        }
    }
    if !failures.isEmpty {
        Issue.record(Comment(rawValue: failures.joined(separator: "\n")))
    }
}

private func runUmlOracle(item: UmlMatrixItem, spec: [String: Any], root: URL) throws {
    if let manuscript = spec["manuscript"] as? String {
        let url = root.appendingPathComponent(manuscript)
        if !FileManager.default.fileExists(atPath: url.path) {
            throw ParseError.message("missing manuscript \(manuscript)")
        }
        return
    }
    let sourceURL = root.appendingPathComponent("fixtures/uml-corpus/\(item.test_id).uml")
    let source = try String(contentsOf: sourceURL, encoding: .utf8)
    if spec["throws"] as? Bool == true {
        var threw = false
        do {
            _ = try UmlParse.parse(source)
        } catch {
            threw = true
        }
        if !threw {
            throw ParseError.message("expected fail-closed rejection")
        }
        return
    }
    let doc = try UmlParse.parse(source)
    if let kind = spec["kind"] as? String {
        #expect(doc.kind.rawValue == kind, "\(item.id) kind")
        if doc.kind.rawValue != kind {
            throw ParseError.message("kind \(doc.kind.rawValue) != \(kind)")
        }
    }
    if let shapes = spec["node_shapes"] as? [String: String] {
        for (id, shape) in shapes {
            let node = doc.nodes.first { $0.id == id }
            if node?.shape.rawValue != shape {
                throw ParseError.message("shape \(id) is \(node?.shape.rawValue ?? "missing")")
            }
        }
    }
    if let stereotypes = spec["stereotypes"] as? [String: Any] {
        for (id, value) in stereotypes {
            let node = doc.nodes.first { $0.id == id }
            if value is NSNull {
                if node?.stereotype != nil {
                    throw ParseError.message("stereotype \(id) should be empty")
                }
            } else if let text = value as? String, node?.stereotype != text {
                throw ParseError.message("stereotype \(id) is \(node?.stereotype ?? "nil")")
            }
        }
    }
    if let compartments = spec["compartments"] as? [String: [String]] {
        for (id, lines) in compartments {
            let node = try #require(doc.nodes.first { $0.id == id })
            let got = node.compartments.flatMap(\.lines)
            for line in lines where !got.contains(line) {
                throw ParseError.message("missing compartment line \(line)")
            }
        }
    }
    if let counts = spec["compartment_count"] as? [String: Int] {
        for (id, count) in counts {
            let node = try #require(doc.nodes.first { $0.id == id })
            if node.compartments.count != count {
                throw ParseError.message("compartment count \(node.compartments.count)")
            }
        }
    }
    if let parents = spec["parents"] as? [String: String] {
        for (id, parent) in parents {
            let node = doc.nodes.first { $0.id == id }
            if node?.parentId != parent {
                throw ParseError.message("parent \(id) is \(node?.parentId ?? "nil")")
            }
        }
    }
    if let edges = spec["edges"] as? [[String: Any]] {
        for edge in edges {
            let match = doc.edges.contains { candidate in
                if let from = edge["from"] as? String, candidate.from != from { return false }
                if let to = edge["to"] as? String, candidate.to != to { return false }
                if let relation = edge["relation"] as? String, candidate.relation.rawValue != relation { return false }
                if let dashed = edge["dashed"] as? Bool, candidate.dashed != dashed { return false }
                return true
            }
            if !match {
                throw ParseError.message("missing edge \(edge)")
            }
        }
    }
    let box = try DiagramPaint.mathBox(document: doc)
    if let glyphs = spec["glyphs"] as? [String] {
        let painted = UmlCoverageOracle.glyphs(box)
        for needle in glyphs where !painted.contains(needle) {
            throw ParseError.message("missing glyph \(needle)")
        }
    }
    if item.oracle.contains("layout") || item.oracle.contains("pdf-glyphs") {
        if let invariants = spec["invariants"] as? [String] {
            for name in invariants where !UmlCoverageOracle.evaluate(name, box: box, document: doc) {
                throw ParseError.message("invariant \(name) failed")
            }
        }
        #expect(box.width > 1)
        #expect(box.height > 1)
    }
}

private func umlRepoRoot() -> URL {
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
        dir.deleteLastPathComponent()
    }
    return dir.deletingLastPathComponent()
}
