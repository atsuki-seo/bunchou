import Foundation

private struct DocumentClassFile: Decodable {
    var canonicalName: String
    var legacyAliases: [String]?
    var paper: String
    var pageWidthPt: Double
    var pageHeightPt: Double
    var defaultColumns: Int
    var marginTopMM: Double
    var marginBottomMM: Double
    var marginLeftMM: Double
    var marginRightMM: Double
    var columnGapMM: Double
    var body: BodyTokens
    var frontMatter: String
    var heading: String
    var theoremNumbering: String
    var displayMathIndented: Bool
    var referenceBracket: Bool
    var headingLevel1SizePt: Double?
}

public enum DocumentClassLoader {
    public static func loadAll() -> (bundles: [String: StyleBundle], aliases: [String: String]) {
        guard let dir = bundleClassesDirectory() else { return fallbackEmbedded() }
        var bundles: [String: StyleBundle] = [:]
        var aliases: [String: String] = [:]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil
        ).filter { $0.pathExtension == "json" }) ?? []
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard let data = try? Data(contentsOf: url),
                  let file = try? JSONDecoder().decode(DocumentClassFile.self, from: data) else { continue }
            let bundle = StyleBundle(
                canonicalName: file.canonicalName,
                paper: file.paper,
                pageWidthPt: file.pageWidthPt,
                pageHeightPt: file.pageHeightPt,
                defaultColumns: file.defaultColumns,
                marginTopMM: file.marginTopMM,
                marginBottomMM: file.marginBottomMM,
                marginLeftMM: file.marginLeftMM,
                marginRightMM: file.marginRightMM,
                columnGapMM: file.columnGapMM,
                body: file.body,
                frontMatter: decodeFrontMatter(file.frontMatter),
                heading: decodeHeading(file.heading),
                theoremNumbering: decodeTheoremNumbering(file.theoremNumbering),
                displayMathIndented: file.displayMathIndented,
                referenceBracket: file.referenceBracket,
                headingLevel1SizePt: file.headingLevel1SizePt
            )
            bundles[file.canonicalName] = bundle
            for alias in file.legacyAliases ?? [] {
                aliases[alias] = file.canonicalName
            }
        }
        if bundles.isEmpty { return fallbackEmbedded() }
        return (bundles, aliases)
    }

    private static func bundleClassesDirectory() -> URL? {
        #if SWIFT_PACKAGE
        return Bundle.module.resourceURL?.appendingPathComponent("DocumentClasses", isDirectory: true)
        #else
        return nil
        #endif
    }

    private static func decodeFrontMatter(_ raw: String) -> FrontMatterKind {
        switch raw {
        case "journal": return .journal
        case "letter": return .letter
        default: return .conference
        }
    }

    private static func decodeHeading(_ raw: String) -> HeadingNumbering {
        switch raw {
        case "jpJournal": return .jpJournal
        case "jpMath": return .jpMath
        case "decimalDot": return .decimalDot
        default: return .none
        }
    }

    private static func decodeTheoremNumbering(_ raw: String) -> TheoremNumbering {
        raw == "perSection" ? .perSection : .sequential
    }

    private static func fallbackEmbedded() -> (bundles: [String: StyleBundle], aliases: [String: String]) {
        (StyleRegistry.legacyEmbeddedBundles, StyleRegistry.legacyEmbeddedAliases)
    }
}