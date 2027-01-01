import Foundation

/// Closed key and value table for document-class JSON. Load walks this table.
enum DocumentClassSchema {
    static let headingIDs: Set<String> = [
        "none", "decimalDot", "sectionTheorem", "jpJournal", "jpMath",
    ]
    static let theoremIDs: Set<String> = ["sequential", "perSection"]
    static let referenceListIDs: Set<String> = ["bracket", "decimal"]
    static let displayMathIDs: Set<String> = ["center", "indentOneEm"]
    static let frontMatterIDs: Set<String> = [
        "article", "letter", "researchArticle", "research-article", "journal", "conference",
    ]
    static let paperIDs: Set<String> = ["A4", "Letter", "US Letter", "US-Letter", "B5", "JIS-B5"]
    static let submissionTrimIDs: Set<String> = ["A4", "A4 horizontal", "US Letter", "Letter", "B5"]
    static let finalTrimIDs: Set<String> = ["A4", "B5", "Letter", "US Letter"]
    static let blockProgressionIDs: Set<String> = [
        "horizontal", "vertical", "yoko", "yokogaki", "lr-tb", "tate", "tategaki", "tb-rl",
    ]
    static let bindingIDs: Set<String> = ["oneside", "twoside"]
    static let slotIDs: Set<String> = Set(PageBandSlot.allCases.map(\.rawValue))
    static let masterIDs: Set<String> = Set(PageMasterName.allCases.map(\.rawValue))
    static let referenceIDs: Set<String> = [
        "marginTop", "marginBottom", "pageTop", "pageBottom", "pageLeft", "pageRight",
        "trimTop", "trimBottom", "trimLeft", "trimRight",
    ]
    static let alignIDs: Set<String> = ["left", "center", "right"]
    static let roleIDs: Set<String> = ["jpSerif", "jpSans", "latinRoman", "latinBold", "mono"]
    static let sourceStringIDs: Set<String> = ["static", "folio", "runningMark", "none"]
    static let sourceKindIDs: Set<String> = ["folio", "runningMark"]
    static let folioScopeIDs: Set<String> = ["body", "sheet"]
    static let folioFormatIDs: Set<String> = ["arabic", "roman"]
    static let captionSideIDs: Set<String> = ["above", "below"]
    static let endnotePlacementIDs: Set<String> = ["paragraph", "document"]
    static let authorOverrideIDs: Set<String> = [
        "font-size", "line-height", "text-align", "heading-font-size", "block-progression",
    ]
    static let sectionAliasIDs: Set<String> = ["acknowledgments", "references", "appendix"]
    static let pageGeometryIDs: Set<String> = ["submission-trim-only"]

    static let rootRequired: Set<String> = [
        "canonicalName", "paper", "pageWidthPt", "pageHeightPt", "defaultColumns",
        "marginTopMM", "marginBottomMM", "marginLeftMM", "marginRightMM", "columnGapMM",
        "body", "frontMatter", "heading", "theoremNumbering", "displayMathIndented",
        "referenceBracket",
    ]
    static let bodyRequired: Set<String> = [
        "fontSize", "lineHeight", "captionSize", "abstractSize", "abstractLeading", "referenceSize",
    ]

    static func validate(root: [String: Any], fileName: String) throws {
        try walk(root, spec: rootSpec, path: "", fileName: fileName)
        try require(root, keys: rootRequired, path: "", fileName: fileName)
        if let body = root["body"] as? [String: Any] {
            try require(body, keys: bodyRequired, path: "body", fileName: fileName)
        }
    }

    static func reject(_ fileName: String, key: String, value: String? = nil) -> ParseError {
        if let value {
            return ParseError.message("\(fileName): rejected key \(key) value \(value)")
        }
        return ParseError.message("\(fileName): rejected key \(key)")
    }

    private static let slotSpec = ObjectSpec(
        fields: [
            "fontSizePt": .number,
            "reference": .closedString(referenceIDs, caseInsensitive: false),
            "offsetMM": .number,
            "insetLeftMM": .number,
            "insetRightMM": .number,
            "inset": .object(ObjectSpec(fields: [
                "leftMM": .number,
                "rightMM": .number,
            ])),
            "align": .closedString(alignIDs, caseInsensitive: false),
            "role": .closedString(roleIDs, caseInsensitive: false),
            "source": .source,
        ]
    )

    private static let rootSpec = ObjectSpec(
        fields: [
            "canonicalName": .string,
            "paper": .closedString(paperIDs, caseInsensitive: true),
            "pageWidthPt": .number,
            "pageHeightPt": .number,
            "defaultColumns": .integer,
            "marginTopMM": .number,
            "marginBottomMM": .number,
            "marginLeftMM": .number,
            "marginRightMM": .number,
            "columnGapMM": .number,
            "body": .object(ObjectSpec(fields: [
                "fontSize": .number,
                "lineHeight": .number,
                "captionSize": .number,
                "abstractSize": .number,
                "abstractLeading": .number,
                "referenceSize": .number,
            ])),
            "frontMatter": .closedString(frontMatterIDs, caseInsensitive: false),
            "frontMatterLayout": .closedString(frontMatterIDs, caseInsensitive: false),
            "heading": .closedString(headingIDs, caseInsensitive: false),
            "theoremNumbering": .closedString(theoremIDs, caseInsensitive: false),
            "displayMathIndented": .bool,
            "referenceBracket": .bool,
            "headingLevel1SizePt": .number,
            "policy": .object(ObjectSpec(fields: [
                "authorMayOverride": .closedStringArray(authorOverrideIDs),
                "submissionFolio": .bool,
                "pageGeometry": .closedString(pageGeometryIDs, caseInsensitive: false),
            ])),
            "contract": .object(ObjectSpec(fields: [
                "submissionTrim": .closedString(submissionTrimIDs, caseInsensitive: false),
                "finalTrim": .closedString(finalTrimIDs, caseInsensitive: false),
                "pageCountGuide": .string,
                "printedPageGuide": .string,
                "spanningTableTop": .string,
            ])),
            "notes": .object(ObjectSpec(fields: [
                "endnote": .object(ObjectSpec(fields: [
                    "idPrefix": .string,
                    "markSymbol": .string,
                    "placement": .closedString(endnotePlacementIDs, caseInsensitive: false),
                ])),
                "warichu": .object(ObjectSpec(fields: [
                    "open": .string,
                    "separator": .string,
                    "close": .string,
                ])),
                "figure": .object(ObjectSpec(fields: [
                    "diagramEnvironment": .string,
                    "wrapBareSource": .bool,
                ])),
            ])),
            "composition": .object(ObjectSpec(fields: [
                "heading": .closedString(headingIDs, caseInsensitive: false),
                "theorem": .closedString(theoremIDs, caseInsensitive: false),
                "referenceList": .closedString(referenceListIDs, caseInsensitive: false),
                "displayMath": .closedString(displayMathIDs, caseInsensitive: false),
            ])),
            "authoring": .object(ObjectSpec(fields: [
                "sectionAliases": .openMap(.closedString(sectionAliasIDs, caseInsensitive: false)),
            ])),
            "blockProgression": .closedString(blockProgressionIDs, caseInsensitive: true),
            "pageStyle": .object(ObjectSpec(fields: [
                "binding": .closedString(bindingIDs, caseInsensitive: false),
                "slots": .closedMap(slotIDs, slotSpec),
                "pageMasters": .closedMap(masterIDs, ObjectSpec(fields: [
                    "slots": .closedMap(slotIDs, slotSpec),
                ])),
            ])),
            "floats": .object(ObjectSpec(fields: [
                "figureCaption": .closedString(captionSideIDs, caseInsensitive: false),
                "tableCaption": .closedString(captionSideIDs, caseInsensitive: false),
                "figurePlacement": .placement,
                "tablePlacement": .placement,
                "spanningPlacement": .placement,
                "figureAllowsHere": .bool,
            ])),
            "tableCellPadEm": .number,
            "measurement": .object(ObjectSpec(fields: [
                "charsPerLineAtDefaultMargins": .number,
                "linesPerColumnAtDefaultMargins": .number,
                "referenceCharsPerLine": .number,
                "profile": .string,
            ])),
        ]
    )

    private struct ObjectSpec: Sendable {
        var fields: [String: Field]
        var keys: Set<String> { Set(fields.keys) }
    }

    private indirect enum Field: Sendable {
        case string
        case closedString(Set<String>, caseInsensitive: Bool)
        case number
        case integer
        case bool
        case placement
        case object(ObjectSpec)
        case closedMap(Set<String>, ObjectSpec)
        case openMap(Field)
        case closedStringArray(Set<String>)
        case source
    }

    private static func require(
        _ obj: [String: Any],
        keys: Set<String>,
        path: String,
        fileName: String
    ) throws {
        for key in keys.sorted() where obj[key] == nil || obj[key] is NSNull {
            let full = path.isEmpty ? key : "\(path).\(key)"
            throw reject(fileName, key: full)
        }
    }

    private static func walk(
        _ value: Any,
        spec: ObjectSpec,
        path: String,
        fileName: String
    ) throws {
        guard let obj = value as? [String: Any] else {
            throw reject(fileName, key: path.isEmpty ? "<root>" : path)
        }
        for key in obj.keys.sorted() {
            let full = path.isEmpty ? key : "\(path).\(key)"
            guard let field = spec.fields[key] else {
                throw reject(fileName, key: full)
            }
            try walkValue(obj[key]!, field: field, path: full, fileName: fileName)
        }
    }

    private static func walkValue(
        _ value: Any,
        field: Field,
        path: String,
        fileName: String
    ) throws {
        if value is NSNull {
            throw reject(fileName, key: path)
        }
        switch field {
        case .string:
            guard value is String else { throw reject(fileName, key: path) }
        case .closedString(let allowed, let caseInsensitive):
            guard let raw = value as? String else { throw reject(fileName, key: path) }
            let ok = caseInsensitive
                ? allowed.contains(where: { $0.lowercased() == raw.lowercased() })
                : allowed.contains(raw)
            if !ok { throw reject(fileName, key: path, value: raw) }
        case .number:
            guard isNumber(value) else { throw reject(fileName, key: path) }
        case .integer:
            guard isInteger(value) else { throw reject(fileName, key: path) }
        case .bool:
            guard isBool(value) else { throw reject(fileName, key: path) }
        case .placement:
            guard let raw = value as? String else { throw reject(fileName, key: path) }
            let letters = raw.lowercased().filter { "htbp".contains($0) }
            if letters.isEmpty || letters.count != raw.lowercased().filter({ !$0.isWhitespace }).count {
                throw reject(fileName, key: path, value: raw)
            }
        case .object(let spec):
            try walk(value, spec: spec, path: path, fileName: fileName)
        case .closedMap(let allowed, let spec):
            guard let obj = value as? [String: Any] else { throw reject(fileName, key: path) }
            for key in obj.keys.sorted() {
                let full = "\(path).\(key)"
                guard allowed.contains(key) else { throw reject(fileName, key: full) }
                try walk(obj[key]!, spec: spec, path: full, fileName: fileName)
            }
        case .openMap(let valueField):
            guard let obj = value as? [String: Any] else { throw reject(fileName, key: path) }
            for key in obj.keys.sorted() {
                try walkValue(obj[key]!, field: valueField, path: "\(path).\(key)", fileName: fileName)
            }
        case .closedStringArray(let allowed):
            guard let items = value as? [Any] else { throw reject(fileName, key: path) }
            for (index, item) in items.enumerated() {
                guard let raw = item as? String else {
                    throw reject(fileName, key: "\(path)[\(index)]")
                }
                if !allowed.contains(raw) {
                    throw reject(fileName, key: path, value: raw)
                }
            }
        case .source:
            try walkSource(value, path: path, fileName: fileName)
        }
    }

    private static func walkSource(_ value: Any, path: String, fileName: String) throws {
        if let raw = value as? String {
            if !sourceStringIDs.contains(raw) {
                throw reject(fileName, key: path, value: raw)
            }
            return
        }
        guard value is [String: Any] else { throw reject(fileName, key: path) }
        try walk(
            value,
            spec: ObjectSpec(fields: [
                "kind": .closedString(sourceKindIDs, caseInsensitive: false),
                "scope": .closedString(folioScopeIDs, caseInsensitive: false),
                "start": .integer,
                "format": .closedString(folioFormatIDs, caseInsensitive: false),
                "streamId": .string,
            ]),
            path: path,
            fileName: fileName
        )
        if let obj = value as? [String: Any], obj["kind"] == nil {
            throw reject(fileName, key: "\(path).kind")
        }
    }

    private static func isBool(_ value: Any) -> Bool {
        // Linux bridges JSON integer 1 to Bool. Trust NSNumber objCType first.
        if let n = value as? NSNumber {
            let type = String(cString: n.objCType)
            return type == "c" || type == "B"
        }
        return value is Bool
    }

    private static func isNumber(_ value: Any) -> Bool {
        if isBool(value) { return false }
        if value is Double || value is Int || value is Float { return true }
        return value is NSNumber
    }

    private static func isInteger(_ value: Any) -> Bool {
        guard isNumber(value) else { return false }
        if value is Int { return true }
        if let d = value as? Double { return d.rounded() == d }
        if let n = value as? NSNumber { return n.doubleValue.rounded() == n.doubleValue }
        return false
    }
}
