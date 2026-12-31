import Foundation
@testable import BunchouCore
import BunchouPDF

enum CharacterizationSupport {
    static let repoRoot: URL = {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
            dir.deleteLastPathComponent()
        }
        return dir.deletingLastPathComponent()
    }()

    static let fixtureRoot = repoRoot.appendingPathComponent("fixtures/characterization", isDirectory: true)

    struct Manifest: Decodable {
        struct ManuscriptPin: Decodable {
            var stem: String
            var manuscript: String
            var pages: Int
            var glyphs: Int
            var blockProgression: String
            var dumpSha256: String
            var stderr: String
        }

        struct DiagnosticPin: Decodable {
            var name: String
            var manuscript: String
            var exit: Int
            var stderr: String
        }

        var manuscripts: [ManuscriptPin]
        var diagnostics: [DiagnosticPin]
    }

    struct DumpLayout: Decodable {
        struct Glyph: Decodable {
            var text: String
            var x: Double
            var y: Double
            var size: Double
            var width: Double
            var ruby: Bool
            var invisible: Bool
            var role: String
            var rotationDeg: Double
        }

        struct Page: Decodable {
            var glyphs: [Glyph]
        }

        struct Overfull: Decodable {
            var pageIndex: Int
            var x: Double
            var y: Double
            var width: Double
            var measureMax: Double
            var kind: String
        }

        var pageWidth: Double
        var pageHeight: Double
        var columns: Int
        var blockProgression: String
        var overfullBoxes: [Overfull]
        var pages: [Page]
    }

    struct PDFObserve: Decodable {
        var textSha256: String
        var bboxSha256: String
        var boxes: [String: String]
    }

    static func loadManifest() throws -> Manifest {
        let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("manifest.json"))
        return try JSONDecoder().decode(Manifest.self, from: data)
    }

    static func layoutManuscript(_ relativePath: String) throws -> (LayoutResult, FontSetMeasurer, FontSet) {
        StyleTestSupport.useReferenceStylesheets()
        let path = repoRoot.appendingPathComponent(relativePath).path
        ResourceLocator.setManuscriptPath(path)
        let source = try String(contentsOfFile: path, encoding: .utf8)
        var manuscript = try Parser.parse(source, path: path)
        try StyleResolution.resolve(&manuscript, cliStyle: nil, configDefaultStyle: nil)
        guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
            throw ParseError.message("font set missing")
        }
        let layout = try Typesetter.layout(manuscript, fonts: fonts)
        return (layout, fonts, set)
    }

    static func nearlyEqual(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) <= 0.00005
    }
}
