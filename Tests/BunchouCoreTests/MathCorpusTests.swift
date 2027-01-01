import Foundation
import Testing
@testable import BunchouCore

private struct MathManifest: Decodable {
    struct Case: Decodable {
        struct Metrics: Decodable {
            struct Box: Decodable { var width: Double; var height: Double; var depth: Double }
            var box_pt: Box
        }
        var id: String
        var enabled: Bool
        var math_style: String
        var math_source: String
        var metrics: Metrics
    }
    var math_size_pt: Double
    var box_tolerance_pt: Double
    var cases: [Case]
}

@Test func mathCorpusBoxesWithinTolerance() throws {
    StyleTestSupport.useReferenceStylesheets()
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let data = try Data(contentsOf: root.appendingPathComponent("fixtures/math-corpus/manifest.json"))
    let manifest = try JSONDecoder().decode(MathManifest.self, from: data)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("fonts unavailable")
        return
    }
    let constants = try MathTableLoader.load(fontPath: set.path(.math) ?? "")

    for entry in manifest.cases where entry.enabled {
        let style: MathStyle = entry.math_style == "display" ? .display : .text
        let box = MathLayout.box(entry.math_source, style: style, size: manifest.math_size_pt, fonts: fonts, constants: constants)
        let goal = entry.metrics.box_pt
        let tol = manifest.box_tolerance_pt
        let widthDelta = abs(box.width - goal.width)
        #expect(widthDelta <= tol, "\(entry.id) width delta \(widthDelta)")
        #expect(abs(box.height - goal.height) <= tol, "\(entry.id) height")
        #expect(abs(box.depth - goal.depth) <= tol, "\(entry.id) depth")
    }
}

@Test func mathSqrtOptionalIndexParses() throws {
    let noads = try MathParse.parse(#"\sqrt[3]{x}"#)
    guard case .radical(_, let index) = noads.first else {
        Issue.record("expected radical")
        return
    }
    #expect(index != nil)
}

@Test func mathAccentHatParses() throws {
    let noads = try MathParse.parse(#"\hat{x}"#)
    guard case .accent(let kind, _) = noads.first else {
        Issue.record("expected accent")
        return
    }
    #expect(kind == "hat")
}

@Test func mathArrayEnvironmentParses() throws {
    let noads = try MathParse.parse(#"\begin{array}{cc} a & b \\ c & d \end{array}"#)
    guard case .matrix(let rows, _, _) = noads.first else {
        Issue.record("expected matrix from array")
        return
    }
    #expect(rows.count == 2)
    #expect(rows[0].count == 2)
}

@Test func mathUnknownEnvFallbackFlattensBody() throws {
    let noads = try MathParse.parse(#"\begin{foo} x + y \end{foo}"#)
    guard case .list(let body) = noads.first else {
        Issue.record("expected flattened list")
        return
    }
    #expect(body.count >= 3)
}

@Test func mathEndEnvMismatchThrows() throws {
    #expect(throws: (any Error).self) {
        _ = try MathParse.parse(#"\begin{align} a \end{cases}"#)
    }
}
