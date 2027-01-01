import Foundation

private struct DocumentClassFile: Decodable {
    var canonicalName: String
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
    var frontMatterLayout: String?
    var heading: String
    var theoremNumbering: String
    var displayMathIndented: Bool
    var referenceBracket: Bool
    var headingLevel1SizePt: Double?
    var policy: PolicyFile?
    var contract: ContractFile?
    var notes: NotesFile?
    var composition: CompositionFile?
    var authoring: AuthoringFile?
    var blockProgression: String?
}

private struct CompositionFile: Decodable {
    var heading: String?
    var theorem: String?
    var referenceList: String?
    var displayMath: String?
}

private struct PolicyFile: Decodable {
    var authorMayOverride: [String]?
    var submissionFolio: Bool?
}

private struct AuthoringFile: Decodable {
    var sectionAliases: [String: String]?
}

private struct ContractFile: Decodable {
    var submissionTrim: String?
    var finalTrim: String?
}

public enum DocumentClassLoader {
    public static func loadAll(extraDirectories: [URL] = []) -> [String: StyleBundle] {
        var bundles: [String: StyleBundle] = [:]
        var dirs: [URL] = []
        if let dir = bundleClassesDirectory() { dirs.append(dir) }
        dirs.append(contentsOf: extraDirectories)
        for dir in dirs {
            let urls = (try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil
            ).filter { $0.pathExtension == "json" }) ?? []
            for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard let data = try? Data(contentsOf: url),
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let bands = PageStyleDecode.bands(from: root["pageStyle"]),
                      let padEm = TableCellPadEmDecode.load(root["tableCellPadEm"]),
                      let file = try? JSONDecoder().decode(DocumentClassFile.self, from: data) else { continue }
                let layoutName = file.frontMatterLayout ?? file.frontMatter
                let steps = FrontMatterLayoutLoader.steps(named: layoutName)
                let comp = file.composition
                let headingPreset = comp?.heading ?? file.heading
                let theoremPreset = comp?.theorem ?? file.theoremNumbering
                let referencePreset = comp?.referenceList ?? (file.referenceBracket ? "bracket" : "decimal")
                let displayPreset = comp?.displayMath ?? (file.displayMathIndented ? "indentOneEm" : "center")
                let progression: BlockProgression = {
                    guard let raw = file.blockProgression?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
                        return .horizontal
                    }
                    return (try? BlockProgressionResolution.mapToken(raw)) ?? .horizontal
                }()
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
                    frontMatterLayout: layoutName,
                    frontMatterSteps: steps,
                    headingRules: CompositionPresets.heading(named: headingPreset),
                    theoremRules: CompositionPresets.theorem(named: theoremPreset),
                    displayMathRules: CompositionPresets.displayMath(named: displayPreset),
                    referenceListRules: CompositionPresets.referenceList(named: referencePreset),
                    headingLevel1SizePt: file.headingLevel1SizePt,
                    authorMayOverride: Set(file.policy?.authorMayOverride ?? ["font-size", "line-height"]),
                    submissionTrim: file.contract?.submissionTrim ?? file.paper,
                    finalTrim: file.contract?.finalTrim ?? file.paper,
                    pageBands: bands,
                    notesPolicy: NotesPolicyDecode.load(file.notes),
                    sectionAliases: file.authoring?.sectionAliases ?? [:],
                    blockProgression: progression,
                    floats: FloatHouseStyleDecode.load(root["floats"]),
                    tableCellPadEm: padEm
                )
                bundles[file.canonicalName] = bundle
            }
        }
        return bundles
    }

    private static func bundleClassesDirectory() -> URL? {
        #if SWIFT_PACKAGE
        return Bundle.module.resourceURL?.appendingPathComponent("DocumentClasses", isDirectory: true)
        #else
        return nil
        #endif
    }

}

enum TableCellPadEmDecode {
    /// Omitted key uses the usual half-em. Values below a quarter em, including 0, reject the class.
    static func load(_ raw: Any?) -> Double? {
        if raw == nil || raw is NSNull { return TableCellPadEm.defaultValue }
        if raw is Bool { return nil }
        let value: Double
        if let d = raw as? Double {
            value = d
        } else if let i = raw as? Int {
            value = Double(i)
        } else if let n = raw as? NSNumber {
            value = n.doubleValue
        } else {
            return nil
        }
        if value + 1e-12 < TableCellPadEm.floor { return nil }
        return value
    }
}
