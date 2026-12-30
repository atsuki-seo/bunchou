import Foundation
import Testing
@testable import BunchouCore

@Test func diagramDisplayLayoutEmitsNodeGlyphs() throws {
    let source = #"""
\begin{diagram}
A \arrow[r, "f"] \arrow[d, "\alpha"'] & B \arrow[d, "\beta"] \\
C \arrow[r, "g"'] & D
\end{diagram}
"""#
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("font missing")
        return
    }
    let box = MathLayout.box(source, style: .display, size: 10.5, fonts: fonts, constants: MathTableLoader.fallback())
    let texts = box.draws.compactMap { d -> String? in
        if case .glyph(let t, _, _) = d.kind { return t }
        return nil
    }
    #expect(texts.contains("𝐴"))
    #expect(texts.contains("𝐷"))
}

@Test func diagramArrowLabelsPaintAsMathGlyphs() throws {
    let source = #"""
\begin{diagram}
A \arrow[r, "f"] & B
\end{diagram}
"""#
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else { return }
    let box = MathLayout.box(source, style: .display, size: 10, fonts: fonts, constants: MathTableLoader.fallback())
  let labels = box.draws.compactMap { d -> String? in
        if case .glyph(let t, let role, _) = d.kind, role == .math, t == "𝑓" || t == "f" { return t }
        return nil
    }
    #expect(!labels.isEmpty)
}

@Test func paperSampleManuscriptDiagramGlyphsOnPage() throws {
    StyleTestSupport.useReferenceStylesheets()
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else { return }
    let src = try String(contentsOf: URL(fileURLWithPath: "examples/paper-sample.bch"), encoding: .utf8)
    var ms = try ParserV2.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let diagramPage = layout.pages.dropFirst().first
    let nodes = diagramPage?.glyphs.filter { ["𝐴", "𝐵", "𝐶", "𝐷"].contains($0.text) } ?? []
    #expect(nodes.count >= 4)
    #expect(nodes.allSatisfy { $0.role == .math })
}