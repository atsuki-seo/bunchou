import Foundation
import Testing
@testable import BunchouCore

@Test func parserRunsWithExplicitCatalogAndLocator() throws {
    let styles = try StyleCatalog.load(extraDirectories: [StyleTestSupport.referenceStylesDirectory])
    let manuscript = CharacterizationSupport.repoRoot.appendingPathComponent("examples/case-c.bch")
    let source = try String(contentsOf: manuscript, encoding: .utf8)
    let resources = ResourceLocator(manuscriptDirectory: manuscript.deletingLastPathComponent().path)
    let parsed = try Parser.parse(source, path: manuscript.path, styles: styles, resources: resources)
    #expect(!parsed.blocks.isEmpty)
    var resolved = parsed
    try StyleResolution.resolve(&resolved, cliStyle: nil, configDefaultStyle: nil, styles: styles)
    #expect(styles.bundle(named: resolved.setup.style) != nil)
}

@Test func mathParseAndLayoutRunWithoutPageTypesetter() throws {
    let noads = try MathParse.parse(#"\frac{a}{b}"#)
    #expect(!noads.isEmpty)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        Issue.record("fonts unavailable")
        return
    }
    let constants = try MathTableLoader.load(fontPath: set.path(.math) ?? "")
    let box = MathLayout.layout(noads, style: .display, size: 10.5, fonts: fonts, constants: constants)
    #expect(box.width > 0)
    #expect(box.height > 0)
}

@Test func pictureParseAndLowerRunWithoutPageTypesetter() throws {
    let picture = try PictureParse.parsePictureSource(#"\draw (0,0) -- (1,0);"#)
    #expect(!picture.body.isEmpty)
    let program = PictureLower.lower(picture)
    #expect(!program.commands.isEmpty)
    #expect(program.bbox.width > 0)
}

@Test func diagramParseLayoutAndPictureLowerRunWithoutPageTypesetter() throws {
    let document = try UmlParse.parse("""
    class
    class Order
    class Line
    Order --> Line
    """)
    #expect(document.kind == .classDiagram)
    let box = try DiagramPaint.mathBox(document: document)
    #expect(box.width > 0)
    #expect(!box.draws.isEmpty)
}
