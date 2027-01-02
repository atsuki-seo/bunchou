import Foundation
import Testing
@testable import BunchouCore
import BunchouPDF

@Test func characterizationManifestPinsRepresentativeManuscripts() throws {
    let manifest = try CharacterizationSupport.loadManifest()
    #expect(manifest.manuscripts.count == 10)
    #expect(manifest.diagnostics.count == 4)
}

@Test func characterizationDumpLayoutMatchesRecordedCoordinates() throws {
    let manifest = try CharacterizationSupport.loadManifest()
    for pin in manifest.manuscripts {
        let dumpURL = CharacterizationSupport.fixtureRoot
            .appendingPathComponent("layout/\(pin.stem).json")
        let dump = try JSONDecoder().decode(
            CharacterizationSupport.DumpLayout.self,
            from: Data(contentsOf: dumpURL)
        )
        let (layout, fonts, _) = try CharacterizationSupport.layoutManuscript(pin.manuscript)
        #expect(layout.pages.count == dump.pages.count, "\(pin.stem) page count")
        #expect(layout.pages.count == pin.pages, "\(pin.stem) recorded page count")
        #expect(CharacterizationSupport.nearlyEqual(layout.pageWidth, dump.pageWidth), "\(pin.stem) pageWidth")
        #expect(CharacterizationSupport.nearlyEqual(layout.pageHeight, dump.pageHeight), "\(pin.stem) pageHeight")
        #expect(layout.columns == dump.columns, "\(pin.stem) columns")
        #expect(layout.blockProgression.rawValue == dump.blockProgression, "\(pin.stem) blockProgression")
        #expect(layout.overfullBoxes.count == dump.overfullBoxes.count, "\(pin.stem) overfull count")
        for (actual, expected) in zip(layout.overfullBoxes, dump.overfullBoxes) {
            #expect(actual.pageIndex == expected.pageIndex, "\(pin.stem) overfull page")
            #expect(CharacterizationSupport.nearlyEqual(actual.x, expected.x), "\(pin.stem) overfull x")
            #expect(CharacterizationSupport.nearlyEqual(actual.y, expected.y), "\(pin.stem) overfull y")
            #expect(CharacterizationSupport.nearlyEqual(actual.width, expected.width), "\(pin.stem) overfull width")
            #expect(CharacterizationSupport.nearlyEqual(actual.measureMax, expected.measureMax), "\(pin.stem) overfull measureMax")
            #expect(actual.kind == expected.kind, "\(pin.stem) overfull kind")
        }
        var glyphCount = 0
        for (pageIndex, page) in layout.pages.enumerated() {
            let expected = dump.pages[pageIndex].glyphs
            #expect(page.glyphs.count == expected.count, "\(pin.stem) page \(pageIndex) glyph count")
            for (gi, glyph) in page.glyphs.enumerated() {
                let recorded = expected[gi]
                glyphCount += 1
                let scalar = glyph.text.unicodeScalars.first
                let width = scalar.map { fonts.advance(of: $0, size: glyph.size, role: glyph.role) } ?? 0
                let matched = glyph.text == recorded.text
                    && CharacterizationSupport.nearlyEqual(glyph.x, recorded.x)
                    && CharacterizationSupport.nearlyEqual(glyph.y, recorded.y)
                    && CharacterizationSupport.nearlyEqual(glyph.size, recorded.size)
                    && glyph.ruby == recorded.ruby
                    && glyph.invisible == recorded.invisible
                    && glyph.role.rawValue == recorded.role
                    && CharacterizationSupport.nearlyEqual(glyph.rotationDeg, recorded.rotationDeg)
                    && CharacterizationSupport.nearlyEqual(width, recorded.width)
                #expect(matched, "\(pin.stem) p\(pageIndex) g\(gi) \(glyph.text) @\(glyph.x),\(glyph.y) != \(recorded.text) @\(recorded.x),\(recorded.y)")
            }
        }
        #expect(glyphCount == pin.glyphs, "\(pin.stem) recorded glyph count")
    }
}

@Test func characterizationParseDiagnosticsMatchRecordedCLI() throws {
    StyleTestSupport.useReferenceStylesheets()
    let manifest = try CharacterizationSupport.loadManifest()
    for pin in manifest.diagnostics {
        let path = CharacterizationSupport.repoRoot.appendingPathComponent(pin.manuscript).path
        let source = try String(contentsOfFile: path, encoding: .utf8)
        do {
            var manuscript = try Parser.parse(source, path: path)
            try StyleResolution.resolve(&manuscript, cliStyle: nil, configDefaultStyle: nil)
            Issue.record("\(pin.name) parsed without error")
        } catch {
            let description = String(describing: error)
            let normalized = description.replacingOccurrences(of: path, with: "\(pin.name).bch")
            #expect(normalized == pin.stderr, "\(pin.name): got \(normalized), recorded \(pin.stderr)")
            #expect(pin.exit == 1)
        }
    }
}

@Test func characterizationPDFObserveMatchesRecordedTextAndBBox() throws {
    let manifest = try CharacterizationSupport.loadManifest()
    let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-char-pdf-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }

    for pin in manifest.manuscripts {
        let (layout, _, set) = try CharacterizationSupport.layoutManuscript(pin.manuscript)
        let pdf = scratch.appendingPathComponent("\(pin.stem).pdf")
        try PDFWriter.write(layout, fonts: set, to: pdf)
        let recorded = try JSONDecoder().decode(
            CharacterizationSupport.PDFObserve.self,
            from: Data(contentsOf: CharacterizationSupport.fixtureRoot.appendingPathComponent("pdf-observe/\(pin.stem).json"))
        )
        let text = try runCapture(toolPath("pdftotext"), [pdf.path, "-"])
        let bbox = try runCapture(toolPath("pdftotext"), ["-bbox", pdf.path, "-"])
        let textHash = try sha256Hex(text)
        let bboxHash = try sha256Hex(bbox)
        let textPreview = String(data: text, encoding: .utf8)?
            .replacingOccurrences(of: "\n", with: "\\n")
            .prefix(240) ?? ""
        #expect(
            textHash == recorded.textSha256,
            "\(pin.stem) pdftotext got \(textHash) recorded \(recorded.textSha256) preview \(textPreview)"
        )
        #expect(
            bboxHash == recorded.bboxSha256,
            "\(pin.stem) pdftotext bbox got \(bboxHash) recorded \(recorded.bboxSha256)"
        )
        let info = try String(data: runCapture(toolPath("pdfinfo"), ["-box", pdf.path]), encoding: .utf8) ?? ""
        for (key, value) in recorded.boxes {
            #expect(info.contains(key), "\(pin.stem) pdfinfo missing \(key)")
            let line = info.split(separator: "\n").first { $0.hasPrefix(key) }.map(String.init) ?? ""
            let observed = line.split(separator: ":", maxSplits: 1).last.map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") } ?? ""
            #expect(observed == value, "\(pin.stem) \(key): \(observed) != \(value)")
        }
    }
}

private func toolPath(_ name: String) -> String {
    let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
    for directory in path.split(separator: ":") {
        let candidate = URL(fileURLWithPath: String(directory)).appendingPathComponent(name).path
        if FileManager.default.isExecutableFile(atPath: candidate) {
            return candidate
        }
    }
    return "/usr/bin/\(name)"
}

private func runCapture(_ launchPath: String, _ arguments: [String]) throws -> Data {
    let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-capture-\(UUID().uuidString)")
    try Data().write(to: outURL)
    defer { try? FileManager.default.removeItem(at: outURL) }
    let handle = try FileHandle(forWritingTo: outURL)
    defer { try? handle.close() }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: launchPath)
    proc.arguments = arguments
    proc.standardOutput = handle
    proc.standardError = FileHandle.nullDevice
    try proc.run()
    proc.waitUntilExit()
    try handle.close()
    guard proc.terminationStatus == 0 else {
        throw ParseError.message("\(launchPath) failed")
    }
    return try Data(contentsOf: outURL)
}

private func sha256Hex(_ data: Data) throws -> String {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-sha-\(UUID().uuidString)")
    try data.write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }
    let hashed = try runCapture(toolPath("sha256sum"), [url.path])
    let text = String(data: hashed, encoding: .utf8) ?? ""
    return String(text.split(separator: " ").first ?? "")
}
