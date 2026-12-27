import Foundation

public struct HeadingLevelRule: Sendable, Codable {
    public var level: Int
    public var template: String
    public var appendixTemplate: String?
}

public struct HeadingRules: Sendable {
    public var levels: [HeadingLevelRule]
    public var skipTitlePrefixes: [String]
    public var honorManualPrefix: Bool

    public static let none = HeadingRules(levels: [], skipTitlePrefixes: ["謝辞", "付録", "参考文献"], honorManualPrefix: true)

    fileprivate struct File: Codable {
        var levels: [HeadingLevelRule]
        var skipTitlePrefixes: [String]
        var honorManualPrefix: Bool?
    }

    fileprivate static func from(file: File) -> HeadingRules {
        HeadingRules(
            levels: file.levels.sorted { $0.level < $1.level },
            skipTitlePrefixes: file.skipTitlePrefixes,
            honorManualPrefix: file.honorManualPrefix ?? true
        )
    }

    public func format(
        _ text: String,
        level: Int,
        inAppendix: Bool,
        section: inout Int,
        subsection: inout Int,
        appendix: inout Int
    ) -> String {
        for prefix in skipTitlePrefixes where text.hasPrefix(prefix) { return text }
        if honorManualPrefix, text.first?.isNumber == true || text.hasPrefix("A") { return text }
        guard !levels.isEmpty else { return text }
        let rule = levels.first { $0.level == level }
            ?? levels.last!
        let template: String
        if inAppendix {
            template = rule.appendixTemplate ?? rule.template
        } else {
            template = rule.template
        }
        if inAppendix {
            if level == 1 {
                appendix += 1
                subsection = 0
            } else {
                if appendix == 0 { appendix = 1 }
                subsection += 1
            }
            let letter = String(UnicodeScalar(64 + min(appendix, 26))!)
            return applyTemplate(template, title: text, section: max(section, 1), subsection: subsection, appendixLetter: letter)
        }
        if level == 1 {
            section += 1
            subsection = 0
        } else {
            if section == 0 { section = 1 }
            subsection += 1
        }
        let letter = String(UnicodeScalar(64 + min(max(appendix, 1), 26))!)
        return applyTemplate(template, title: text, section: section, subsection: subsection, appendixLetter: letter)
    }

    private func applyTemplate(_ template: String, title: String, section: Int, subsection: Int, appendixLetter: String) -> String {
        template
            .replacingOccurrences(of: "{title}", with: title)
            .replacingOccurrences(of: "{section}", with: "\(section)")
            .replacingOccurrences(of: "{subsection}", with: "\(subsection)")
            .replacingOccurrences(of: "{appendixLetter}", with: appendixLetter)
    }
}

public struct TheoremKindRule: Sendable, Codable {
    public var runningLabel: String
    public var xrefLabel: String
}

public struct TheoremRules: Sendable {
    public var perSection: Bool
    public var kinds: [TheoremKind: TheoremKindRule]

    fileprivate struct File: Codable {
        var perSection: Bool
        var kinds: [String: TheoremKindRule]
    }

    fileprivate static func from(file: File) -> TheoremRules {
        var mapped: [TheoremKind: TheoremKindRule] = [:]
        for (key, rule) in file.kinds {
            guard let kind = TheoremKind(rawValue: key) else { continue }
            mapped[kind] = rule
        }
        return TheoremRules(perSection: file.perSection, kinds: mapped)
    }

    func runningLabel(kind: TheoremKind, section: Int, index: Int) -> String {
        guard let rule = kinds[kind] else { return "" }
        return substitute(rule.runningLabel, section: section, index: index)
    }

    func xrefLabel(kind: TheoremKind, section: Int, index: Int) -> String {
        guard let rule = kinds[kind] else { return "" }
        return substitute(rule.xrefLabel, section: section, index: index)
    }

    private func substitute(_ template: String, section: Int, index: Int) -> String {
        template
            .replacingOccurrences(of: "{section}", with: "\(max(section, 1))")
            .replacingOccurrences(of: "{n}", with: "\(index)")
    }
}

public struct ReferenceListRules: Sendable {
    public var entryPrefix: String

    fileprivate struct File: Codable {
        var entryPrefix: String
    }

    fileprivate static func from(file: File) -> ReferenceListRules {
        ReferenceListRules(entryPrefix: file.entryPrefix)
    }

    func prefix(for index: Int) -> String {
        entryPrefix.replacingOccurrences(of: "{n}", with: "\(index)")
    }
}

public enum DisplayMathPlacement: String, Sendable, Codable {
    case center
    case indentOneEm
}

public struct DisplayMathRules: Sendable {
    public var placement: DisplayMathPlacement

    fileprivate struct File: Codable {
        var placement: DisplayMathPlacement
    }

    fileprivate static func from(file: File) -> DisplayMathRules {
        DisplayMathRules(placement: file.placement)
    }
}

public enum CompositionPresets {
    private static let headingAliases: [String: String] = [
        "none": "heading-none",
        "decimaldot": "heading-decimal-dot",
        "decimalDot": "heading-decimal-dot",
        "jpjournal": "heading-decimal-dot",
        "jpJournal": "heading-decimal-dot",
        "sectiontheorem": "heading-section-theorem",
        "sectionTheorem": "heading-section-theorem",
        "jpmath": "heading-section-theorem",
        "jpMath": "heading-section-theorem",
    ]

    private static let theoremAliases: [String: String] = [
        "sequential": "theorem-sequential",
        "persection": "theorem-per-section",
        "perSection": "theorem-per-section",
    ]

    private static let referenceAliases: [String: String] = [
        "bracket": "reference-bracket",
        "decimal": "reference-decimal",
    ]

    private static let displayAliases: [String: String] = [
        "center": "display-math-center",
        "indentoneem": "display-math-indent-one-em",
        "indentOneEm": "display-math-indent-one-em",
    ]

    public static func heading(named raw: String) -> HeadingRules {
        guard let file: HeadingRules.File = load(preset: raw, aliases: headingAliases) else {
            return .none
        }
        return HeadingRules.from(file: file)
    }

    public static func theorem(named raw: String) -> TheoremRules {
        guard let file: TheoremRules.File = load(preset: raw, aliases: theoremAliases) else {
            return theorem(named: "sequential")
        }
        return TheoremRules.from(file: file)
    }

    public static func referenceList(named raw: String) -> ReferenceListRules {
        guard let file: ReferenceListRules.File = load(preset: raw, aliases: referenceAliases) else {
            return referenceList(named: "decimal")
        }
        return ReferenceListRules.from(file: file)
    }

    public static func displayMath(named raw: String) -> DisplayMathRules {
        guard let file: DisplayMathRules.File = load(preset: raw, aliases: displayAliases) else {
            return displayMath(named: "center")
        }
        return DisplayMathRules.from(file: file)
    }

    public static func referenceList(fromBracketFlag bracket: Bool) -> ReferenceListRules {
        referenceList(named: bracket ? "bracket" : "decimal")
    }

    public static func displayMath(fromIndentedFlag indented: Bool) -> DisplayMathRules {
        displayMath(named: indented ? "indentOneEm" : "center")
    }

    private static func load<T: Decodable>(preset raw: String, aliases: [String: String]) -> T? {
        let key = aliases[raw] ?? aliases[raw.lowercased()] ?? raw
        let normalized = key.hasPrefix("heading-") || key.hasPrefix("theorem-") || key.hasPrefix("reference-") || key.hasPrefix("display-math-")
            ? key
            : "\(key)"
        guard let url = bundleURL()?.appendingPathComponent("\(normalized).json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func bundleURL() -> URL? {
        #if SWIFT_PACKAGE
        return Bundle.module.resourceURL?.appendingPathComponent("CompositionPresets", isDirectory: true)
        #else
        return nil
        #endif
    }
}