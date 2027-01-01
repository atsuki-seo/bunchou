import Foundation
import Testing
@testable import BunchouCore

private let shippedArticleJSON: URL = {
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
        dir.deleteLastPathComponent()
    }
    return dir.deletingLastPathComponent()
        .appendingPathComponent("Sources/BunchouCore/DocumentClasses/article.json")
}()

private func writePadClass(name: String, pad: Any?, in dir: URL) throws {
    var object = try JSONSerialization.jsonObject(with: Data(contentsOf: shippedArticleJSON)) as! [String: Any]
    object["canonicalName"] = name
    if let pad {
        object["tableCellPadEm"] = pad
    } else {
        object.removeValue(forKey: "tableCellPadEm")
    }
    let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: dir.appendingPathComponent("\(name).json"))
}

private func catalog(for dir: URL) -> StyleCatalog {
    StyleCatalog.load(extraDirectories: [dir])
}

private func tableManuscript(style: String) -> String {
    """
    ---
    profile: \(style)
    title: 題
    ---
    ```bunchou-table
    | 量 | 値 |
    | 質量 | 1 |
    ```
    """
}

private func layoutTable(style: String, styles: StyleCatalog) throws -> LayoutResult {
    var ms = try Parser.parse(tableManuscript(style: style))
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil, styles: styles)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "font set missing"])
    }
    return try Typesetter.layout(ms, fonts: fonts, styles: styles)
}

@Test func shippedArticleUsesHalfEmTableCellPad() {
    let styles = StyleCatalog.load()
    guard let bundle = styles.bundle(named: "article") else {
        Issue.record("missing article")
        return
    }
    #expect(bundle.tableCellPadEm == TableCellPadEm.defaultValue)
}

@Test func omittedTableCellPadEmUsesHalfEm() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try writePadClass(name: "pad-omitted", pad: nil, in: dir)
    guard let bundle = catalog(for: dir).bundle(named: "pad-omitted") else {
        Issue.record("omitted tableCellPadEm dropped the class")
        return
    }
    #expect(bundle.tableCellPadEm == TableCellPadEm.defaultValue)
}

@Test func quarterEmTableCellPadEmLoads() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try writePadClass(name: "pad-quarter", pad: 0.25, in: dir)
    guard let bundle = catalog(for: dir).bundle(named: "pad-quarter") else {
        Issue.record("quarter tableCellPadEm dropped the class")
        return
    }
    #expect(bundle.tableCellPadEm == TableCellPadEm.floor)
}

@Test func zeroTableCellPadEmRejectsTheClass() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try writePadClass(name: "pad-zero", pad: 0, in: dir)
    let styles = catalog(for: dir)
    #expect(styles.bundle(named: "pad-zero") == nil)
    var ms = try Parser.parse(tableManuscript(style: "pad-zero"))
    #expect(throws: ParseError.self) {
        try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil, styles: styles)
    }
}

@Test func belowFloorTableCellPadEmRejectsTheClass() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try writePadClass(name: "pad-narrow", pad: 0.1, in: dir)
    #expect(catalog(for: dir).bundle(named: "pad-narrow") == nil)
}

@Test func quarterEmTableCellPadMovesGlyphsCloserToTheColumnThanHalfEm() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try writePadClass(name: "pad-half", pad: 0.5, in: dir)
    try writePadClass(name: "pad-quarter-layout", pad: 0.25, in: dir)
    let styles = catalog(for: dir)
    let half = try layoutTable(style: "pad-half", styles: styles)
    let quarter = try layoutTable(style: "pad-quarter-layout", styles: styles)
    let halfGlyph = half.pages.flatMap(\.glyphs).first { $0.text == "質" && !$0.invisible }
    let quarterGlyph = quarter.pages.flatMap(\.glyphs).first { $0.text == "質" && !$0.invisible }
    #expect(halfGlyph != nil)
    #expect(quarterGlyph != nil)
    guard let halfGlyph, let quarterGlyph else { return }
    let cellSize = 10.5 * 0.95
    #expect(halfGlyph.x - quarterGlyph.x > cellSize * 0.2)
    #expect(halfGlyph.x - quarterGlyph.x < cellSize * 0.3)
}
