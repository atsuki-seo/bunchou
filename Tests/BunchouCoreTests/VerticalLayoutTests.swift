import Testing
@testable import BunchouCore
import BunchouPDF
import Foundation

@Test func verticalMixedPlacesLatinWithRotation() throws {
    let src = """
    ---
    profile: article-1col-vertical
    language: mixed
    ---

    日本語と English が混在。
    """
    StyleRegistry.extraStyleDirectories = [
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("examples/styles"),
    ]
    StyleRegistry.resetCaches()
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet() else {
        Issue.record("font set missing")
        return
    }
    guard let fonts = FontSetMeasurer(set: set) else {
        Issue.record("font measurer missing")
        return
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let latin = layout.pages.flatMap(\.glyphs).filter { $0.text == "E" || $0.text == "n" }
    #expect(!latin.isEmpty)
    #expect(latin.allSatisfy { $0.role == .latinRoman })
    #expect(latin.contains { abs($0.rotationDeg + 90) < 0.1 })
    let latinScalars = Array(
        Set(
            layout.pages.flatMap(\.glyphs)
                .filter { $0.role == .latinRoman }
                .flatMap { $0.text.unicodeScalars }
                .map(\.value)
        )
    ).sorted()
    #expect(latinScalars.contains(UInt32(UnicodeScalar("E").value)))
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("vertical-latin.pdf")
    try PDFWriter.write(layout, fonts: set, to: url)
}

@Test func verticalReferenceLoadsPageBandAndTableBlocks() throws {
    StyleRegistry.extraStyleDirectories = [
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("examples/styles"),
    ]
    StyleRegistry.resetCaches()
    let src = try String(contentsOf: URL(fileURLWithPath: "examples/vertical-reference-repr.txt"), encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
  #expect(ms.bandLiterals[PageBandLiteralKey(slot: .bottomCenter, master: nil)] == "V-REF")
    let bundle = StyleRegistry.resolvedBundle(for: ms.setup.style)
    #expect(bundle?.pageBands.slots[.bottomCenter] != nil)
    let hasTable = ms.blocks.contains { if case .table = $0 { return true }; return false }
    #expect(hasTable)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else { return }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let bandText = layout.pages.flatMap(\.glyphs).map(\.text).joined()
    #expect(bandText.contains("V-REF"))
}

// MARK: - helpers for embedded table / band oracles

private func verticalReferenceLayout() throws -> (LayoutResult, FontSet) {
    StyleRegistry.extraStyleDirectories = [
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("examples/styles"),
    ]
    StyleRegistry.resetCaches()
    let src = try String(contentsOf: URL(fileURLWithPath: "examples/vertical-reference-repr.txt"), encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet() else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    guard let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 2, userInfo: [NSLocalizedDescriptionKey: "font measurer missing"])
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    return (layout, set)
}

private func kihonForVerticalReference() throws -> KihonFrame {
    StyleRegistry.resetCaches()
    let src = try String(contentsOf: URL(fileURLWithPath: "examples/vertical-reference-repr.txt"), encoding: .utf8)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let bundle = StyleRegistry.resolvedBundle(for: ms.setup.style) else {
        throw NSError(domain: "test", code: 3)
    }
    _ = bundle
    let pageBoxes = PageBoxSetResolve.resolve(bundle: bundle, trimMode: ms.setup.trim)
    let pageW = pageBoxes.trimWidthPt
    let pageH = pageBoxes.trimHeightPt
    let setup = ms.setup
    let left = setup.marginLeftMM * 72.0 / 25.4
    let right = pageW - setup.marginRightMM * 72.0 / 25.4
    let top = pageH - setup.marginTopMM * 72.0 / 25.4
    let bottom = setup.marginBottomMM * 72.0 / 25.4
    return KihonFrame(left: left, right: right, top: top, bottom: bottom)
}

private func glyphInkBBox(_ g: PlacedGlyph, measurer: TextMeasuring) -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
    let w = Typesetter.width(of: g.text, size: g.size, measurer: measurer, role: g.role)
    let h = g.size * 1.08
    if abs(g.rotationDeg) > 0.01 {
        return (g.x, g.y - h, g.x + h, g.y + w)
    }
    return (g.x, g.y, g.x + w, g.y + h)
}

private func intersectsKihon(_ box: (minX: Double, minY: Double, maxX: Double, maxY: Double), kihon: KihonFrame) -> Bool {
    let ixMin = max(box.minX, kihon.left)
    let iyMin = max(box.minY, kihon.bottom)
    let ixMax = min(box.maxX, kihon.right)
    let iyMax = min(box.maxY, kihon.top)
    return ixMax > ixMin && iyMax > iyMin
}

@Test func verticalEmbeddedTableCellGlyphsIntersectKihon() throws {
    let (layout, set) = try verticalReferenceLayout()
    guard let fonts = FontSetMeasurer(set: set) else { return }
    let kihon = try kihonForVerticalReference()
    let measurer = fonts.measurer(.jpSerif)
    let markers = ["項", "目", "progression", "vertical", "pitch"]
    let cellGlyphs = layout.pages.flatMap(\.glyphs).filter { markers.contains($0.text) }
  #expect(!cellGlyphs.isEmpty)
    for g in cellGlyphs {
        let box = glyphInkBBox(g, measurer: measurer)
        #expect(intersectsKihon(box, kihon: kihon), "glyph \(g.text) at \(g.x),\(g.y) outside kihon")
    }
}

@Test func verticalReferenceWarichuKentenFootnoteGlyphs() throws {
    let (layout, _) = try verticalReferenceLayout()
    let glyphs = layout.pages.flatMap(\.glyphs)
    let texts = glyphs.map(\.text)
    let blob = texts.joined()
    #expect(texts.contains("上"))
    #expect(texts.contains("段"))
    #expect(texts.contains("下"))
    #expect(texts.contains("•"))
    #expect(blob.contains("VERT_FN_BODY"))
}

@Test func verticalLineOverfullRecorded() throws {
    let upper = String(repeating: "上", count: 28)
    let lower = String(repeating: "下", count: 28)
    let src = """
    ---
    profile: article-1col-vertical
    ---

    〔\(upper)｜\(lower)〕は一行に収まらない割注である。
    """
    StyleRegistry.extraStyleDirectories = [
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("examples/styles"),
    ]
    StyleRegistry.resetCaches()
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    ms.setup.marginTopMM = 230
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else { return }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    #expect(layout.overfullBoxes.contains { $0.kind == "paragraph" })
}

@Test func verticalReferencePDFExposesTableCellsAndPageBand() throws {
    let (layout, set) = try verticalReferenceLayout()
    _ = layout
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("vertical-ref-oracle.pdf")
    try PDFWriter.write(layout, fonts: set, to: url)
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/pdftotext")
    proc.arguments = ["-bbox", url.path, "-"]
    let pipe = Pipe()
    proc.standardOutput = pipe
    try proc.run()
    proc.waitUntilExit()
    let xml = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
  #expect(xml.contains("progression"))
  #expect(xml.contains("項") || xml.contains(">項<"))
  #expect(xml.contains("V-REF"))
}