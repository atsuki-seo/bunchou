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
    public static func loadAll(extraDirectories: [URL] = []) throws -> [String: StyleBundle] {
        var bundles: [String: StyleBundle] = [:]
        var dirs: [URL] = []
        if let dir = bundleClassesDirectory() { dirs.append(dir) }
        dirs.append(contentsOf: extraDirectories)
        for dir in dirs {
            let urls: [URL]
            do {
                urls = try FileManager.default.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: nil
                ).filter { $0.pathExtension == "json" }
            } catch {
                throw ParseError.message("\(dir.lastPathComponent): rejected key <directory>")
            }
            for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                let bundle = try loadFile(url)
                bundles[bundle.canonicalName] = bundle
            }
        }
        return bundles
    }

    public static func loadFile(_ url: URL) throws -> StyleBundle {
        let fileName = url.lastPathComponent
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ParseError.message("\(fileName): rejected key <file>")
        }
        let raw: Any
        do {
            raw = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw ParseError.message("\(fileName): rejected key JSON")
        }
        guard let root = raw as? [String: Any] else {
            throw DocumentClassSchema.reject(fileName, key: "<root>")
        }
        try DocumentClassSchema.validate(root: root, fileName: fileName)
        let file: DocumentClassFile
        do {
            file = try JSONDecoder().decode(DocumentClassFile.self, from: data)
        } catch {
            throw ParseError.message("\(fileName): rejected key decode")
        }
        let bands = try PageStyleDecode.bands(from: root["pageStyle"], fileName: fileName)
        let padEm = try TableCellPadEmDecode.load(root["tableCellPadEm"], fileName: fileName)
        let layoutName = file.frontMatterLayout ?? file.frontMatter
        let steps = try FrontMatterLayoutLoader.steps(named: layoutName, fileName: fileName)
        let comp = file.composition
        let headingPreset = comp?.heading ?? file.heading
        let theoremPreset = comp?.theorem ?? file.theoremNumbering
        let referencePreset = comp?.referenceList ?? (file.referenceBracket ? "bracket" : "decimal")
        let displayPreset = comp?.displayMath ?? (file.displayMathIndented ? "indentOneEm" : "center")
        let progression: BlockProgression
        if let rawProgression = file.blockProgression?.trimmingCharacters(in: .whitespacesAndNewlines), !rawProgression.isEmpty {
            do {
                progression = try BlockProgressionResolution.mapToken(rawProgression)
            } catch {
                throw DocumentClassSchema.reject(fileName, key: "blockProgression", value: rawProgression)
            }
        } else {
            progression = .horizontal
        }
        return StyleBundle(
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
            headingRules: try CompositionPresets.heading(named: headingPreset, fileName: fileName),
            theoremRules: try CompositionPresets.theorem(named: theoremPreset, fileName: fileName),
            displayMathRules: try CompositionPresets.displayMath(named: displayPreset, fileName: fileName),
            referenceListRules: try CompositionPresets.referenceList(named: referencePreset, fileName: fileName),
            headingLevel1SizePt: file.headingLevel1SizePt,
            authorMayOverride: Set(file.policy?.authorMayOverride ?? ["font-size", "line-height"]),
            submissionTrim: file.contract?.submissionTrim ?? file.paper,
            finalTrim: file.contract?.finalTrim ?? file.paper,
            pageBands: bands,
            notesPolicy: try NotesPolicyDecode.load(file.notes, fileName: fileName),
            sectionAliases: file.authoring?.sectionAliases ?? [:],
            blockProgression: progression,
            floats: try FloatHouseStyleDecode.load(root["floats"], fileName: fileName),
            tableCellPadEm: padEm
        )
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
    static func load(_ raw: Any?, fileName: String) throws -> Double {
        if raw == nil || raw is NSNull { return TableCellPadEm.defaultValue }
        if raw is Bool {
            throw DocumentClassSchema.reject(fileName, key: "tableCellPadEm")
        }
        let value: Double
        if let d = raw as? Double {
            value = d
        } else if let i = raw as? Int {
            value = Double(i)
        } else if let n = raw as? NSNumber {
            value = n.doubleValue
        } else {
            throw DocumentClassSchema.reject(fileName, key: "tableCellPadEm")
        }
        if value + 1e-12 < TableCellPadEm.floor {
            throw DocumentClassSchema.reject(fileName, key: "tableCellPadEm", value: String(value))
        }
        return value
    }
}
