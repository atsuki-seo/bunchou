public enum PageFurnitureMode: Sendable, Equatable {
    case none
    case whenTrim(FurnitureWhen, FinalPageFurniture)
}

public enum FurnitureWhen: String, Sendable {
    case submission
    case final
    case always
}

public enum FurnitureReference: String, Sendable {
    case kihonTop
    case kihonBottom
}

public enum RunningHeadSource: String, Sendable {
    case headingMarkOnPage
    case persistentHeading
}

public enum MetadataPageFilter: String, Sendable {
    case all
    case first
    case body
}

public struct MetadataLineSpec: Sendable, Equatable {
    public var fields: [String]
    public var format: String
    public var fontSizePt: Double
    public var reference: FurnitureReference
    public var offsetMM: Double
    public var insetLeftMM: Double
    public var insetRightMM: Double
    public var align: TextAlign
    public var when: FurnitureWhen
    public var page: MetadataPageFilter
    public var role: FontRole

    public init(
        fields: [String],
        format: String,
        fontSizePt: Double,
        reference: FurnitureReference,
        offsetMM: Double,
        insetLeftMM: Double,
        insetRightMM: Double,
        align: TextAlign,
        when: FurnitureWhen,
        page: MetadataPageFilter,
        role: FontRole
    ) {
        self.fields = fields
        self.format = format
        self.fontSizePt = fontSizePt
        self.reference = reference
        self.offsetMM = offsetMM
        self.insetLeftMM = insetLeftMM
        self.insetRightMM = insetRightMM
        self.align = align
        self.when = when
        self.page = page
        self.role = role
    }
}

public struct FinalPageFurniture: Sendable, Equatable {
    public var runningHead: FurnitureLineSpec?
    public var folio: FurnitureLineSpec?
    public var metadataLines: [MetadataLineSpec]

    public init(runningHead: FurnitureLineSpec?, folio: FurnitureLineSpec?, metadataLines: [MetadataLineSpec] = []) {
        self.runningHead = runningHead
        self.folio = folio
        self.metadataLines = metadataLines
    }
}

public struct FurnitureLineSpec: Sendable, Equatable {
    public var fontSizePt: Double
    public var reference: FurnitureReference
    public var offsetMM: Double
    public var insetLeftMM: Double
    public var insetRightMM: Double
    public var align: TextAlign

    public init(
        fontSizePt: Double,
        reference: FurnitureReference,
        offsetMM: Double,
        insetLeftMM: Double,
        insetRightMM: Double,
        align: TextAlign
    ) {
        self.fontSizePt = fontSizePt
        self.reference = reference
        self.offsetMM = offsetMM
        self.insetLeftMM = insetLeftMM
        self.insetRightMM = insetRightMM
        self.align = align
    }
}

enum PageStyleDecode {
    static func furniture(from file: PageStyleFile?) -> PageFurnitureMode {
        guard let file else { return .none }
        switch file.furniture ?? "none" {
        case "finalRelative", "final":
            let when = FurnitureWhen(rawValue: file.when ?? "final") ?? .final
            return .whenTrim(when, FinalPageFurniture(
                runningHead: decodeLine(file.runningHead, defaultSource: .headingMarkOnPage),
                folio: decodeLine(file.folio, defaultSource: nil),
                metadataLines: decodeMetadata(file.metadataLines)
            ))
        default:
            return .none
        }
    }

    static func decodeMetadata(_ lines: [MetadataLineFile]?) -> [MetadataLineSpec] {
        guard let lines else { return [] }
        return lines.compactMap { line in
            guard !line.format.isEmpty, !line.fields.isEmpty else { return nil }
            let ref = FurnitureReference(rawValue: line.reference ?? "kihonTop") ?? .kihonTop
            let when = FurnitureWhen(rawValue: line.when ?? "final") ?? .final
            let page = MetadataPageFilter(rawValue: line.page ?? "all") ?? .all
            return MetadataLineSpec(
                fields: line.fields,
                format: line.format,
                fontSizePt: line.fontSizePt ?? 9,
                reference: ref,
                offsetMM: line.offsetMM ?? 0,
                insetLeftMM: line.insetLeftMM ?? 0,
                insetRightMM: line.insetRightMM ?? 0,
                align: decodeAlign(line.align),
                when: when,
                page: page,
                role: decodeFontRole(line.role)
            )
        }
    }

    static func decodeFontRole(_ raw: String?) -> FontRole {
        switch raw?.lowercased() {
        case "jpsans": return .jpSans
        case "latinroman": return .latinRoman
        case "latinbold": return .latinBold
        case "mono": return .mono
        default: return .jpSerif
        }
    }

    static func formatMetadata(_ format: String, metadata: ArticleMetadata) -> String? {
        var out = format
        var used = false
        let values: [(String, String?)] = [
            ("receivedDate", metadata.receivedDate),
            ("acceptedDate", metadata.acceptedDate),
            ("volume", metadata.volume),
            ("issue", metadata.issue),
        ]
        for (key, value) in values {
            let token = "{\(key)}"
            if out.contains(token) {
                guard let value, !value.isEmpty else { return nil }
                out = out.replacingOccurrences(of: token, with: value)
                used = true
            }
        }
        return used ? out : nil
    }

    private static func decodeLine(_ file: FurnitureLineFile?, defaultSource: RunningHeadSource?) -> FurnitureLineSpec? {
        guard let file else { return nil }
        let ref: FurnitureReference
        if let raw = file.reference {
            ref = FurnitureReference(rawValue: raw) ?? .kihonBottom
        } else if let offsetBottom = file.offsetBottomMM {
            ref = .kihonBottom
            return FurnitureLineSpec(
                fontSizePt: file.fontSizePt ?? 9,
                reference: ref,
                offsetMM: offsetBottom,
                insetLeftMM: file.insetLeftMM ?? 0,
                insetRightMM: file.insetRightMM ?? 0,
                align: decodeAlign(file.align)
            )
        } else {
            ref = file.offsetTopMM != nil ? .kihonTop : (defaultSource != nil ? .kihonTop : .kihonBottom)
        }
        let offset = file.offsetMM ?? file.offsetTopMM ?? file.offsetBottomMM ?? 0
        return FurnitureLineSpec(
            fontSizePt: file.fontSizePt ?? 9,
            reference: ref,
            offsetMM: offset,
            insetLeftMM: file.insetLeftMM ?? 0,
            insetRightMM: file.insetRightMM ?? 0,
            align: decodeAlign(file.align)
        )
    }

    static func decodeAlign(_ raw: String?) -> TextAlign {
        switch raw?.lowercased() {
        case "center", "centre": return .center
        case "right": return .right
        case "left": return .left
        default: return .left
        }
    }

    static func decodeRunningHeadSource(_ raw: String?) -> RunningHeadSource {
        RunningHeadSource(rawValue: raw ?? "") ?? .headingMarkOnPage
    }
}

struct MetadataLineFile: Decodable {
    var fields: [String]
    var format: String
    var fontSizePt: Double?
    var reference: String?
    var offsetMM: Double?
    var insetLeftMM: Double?
    var insetRightMM: Double?
    var align: String?
    var when: String?
    var page: String?
    var role: String?
}

struct PageStyleFile: Decodable {
    var furniture: String?
    var when: String?
    var runningHeadSource: String?
    var runningHead: FurnitureLineFile?
    var folio: FurnitureLineFile?
    var metadataLines: [MetadataLineFile]?
}

struct FurnitureLineFile: Decodable {
    var fontSizePt: Double?
    var reference: String?
    var offsetMM: Double?
    var offsetTopMM: Double?
    var offsetBottomMM: Double?
    var insetLeftMM: Double?
    var insetRightMM: Double?
    var align: String?
}

public struct KihonFrame: Sendable {
    public var left: Double
    public var right: Double
    public var top: Double
    public var bottom: Double
}

enum PageFurniture {
    static func emit(
        mode: PageFurnitureMode,
        trim: String,
        frame: KihonFrame,
        runningHead: String?,
        folio: Int,
        metadata: ArticleMetadata,
        isFirstBodyPage: Bool,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) {
        guard case .whenTrim(let defaultWhen, let spec) = mode else { return }

        if trimMatches(defaultWhen, trim: trim) {
            if let rh = spec.runningHead, let text = runningHead, !text.isEmpty {
                placeLine(rh, text: text, frame: frame, measurer: measurer, role: .jpSans, into: &glyphs)
            }
            if let fo = spec.folio {
                placeLine(fo, text: "\(folio)", frame: frame, measurer: measurer, role: .latinRoman, into: &glyphs)
            }
        }

        for meta in spec.metadataLines where trimMatches(meta.when, trim: trim) {
            switch meta.page {
            case .first where !isFirstBodyPage: continue
            case .body where isFirstBodyPage: continue
            default: break
            }
            guard let text = PageStyleDecode.formatMetadata(meta.format, metadata: metadata) else { continue }
            let line = FurnitureLineSpec(
                fontSizePt: meta.fontSizePt,
                reference: meta.reference,
                offsetMM: meta.offsetMM,
                insetLeftMM: meta.insetLeftMM,
                insetRightMM: meta.insetRightMM,
                align: meta.align
            )
            placeLine(line, text: text, frame: frame, measurer: measurer, role: meta.role, into: &glyphs)
        }
    }

    private static func trimMatches(_ when: FurnitureWhen, trim: String) -> Bool {
        switch when {
        case .always: return true
        case .final: return trim == "final"
        case .submission: return trim == "submission"
        }
    }

    private static func placeLine(
        _ spec: FurnitureLineSpec,
        text: String,
        frame: KihonFrame,
        measurer: TextMeasuring,
        role: FontRole,
        into glyphs: inout [PlacedGlyph]
    ) {
        let anchorY: Double
        switch spec.reference {
        case .kihonTop: anchorY = frame.top
        case .kihonBottom: anchorY = frame.bottom
        }
        let y = anchorY + spec.offsetMM * Typesetter.mm
        let boxL = frame.left + spec.insetLeftMM * Typesetter.mm
        let boxR = frame.right - spec.insetRightMM * Typesetter.mm
        let w = Typesetter.width(of: text, size: spec.fontSizePt, measurer: measurer, role: role)
        var x = boxL
        switch spec.align {
        case .center: x = boxL + max(0, (boxR - boxL - w) / 2)
        case .right: x = boxR - w
        default: break
        }
        Typesetter.place(text, x: x, y: y, size: spec.fontSizePt, measurer: measurer, role: role, into: &glyphs)
    }
}