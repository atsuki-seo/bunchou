import Foundation
@testable import BunchouCore

enum StyleTestSupport {
    static let referenceStylesDirectory: URL = {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
            dir.deleteLastPathComponent()
        }
        return dir.deletingLastPathComponent().appendingPathComponent("examples/styles", isDirectory: true)
    }()

    static func useReferenceStylesheets() {
        StyleRegistry.extraStyleDirectories = [referenceStylesDirectory]
        StyleRegistry.resetCaches()
    }

    /// Wrap Design Alpha YAML front matter around a body fragment for parser tests.
    static func v2Manuscript(
        profile: String? = "article-2col-tight",
        title: String = "t",
        extraFrontMatter: [String] = [],
        abstract: String? = "a",
        body: String
    ) -> String {
        var lines = ["---"]
        if let profile { lines.append("profile: \(profile)") }
        lines.append("title: \(title)")
        if let abstract { lines.append("abstract: \(abstract)") }
        lines.append(contentsOf: extraFrontMatter)
        lines.append("---")
        lines.append(body)
        return lines.joined(separator: "\n")
    }

}