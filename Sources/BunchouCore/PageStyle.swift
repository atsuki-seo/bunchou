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

public struct FinalPageFurniture: Sendable, Equatable {
    public var runningHead: FurnitureLineSpec?
    public var folio: FurnitureLineSpec?

    public init(runningHead: FurnitureLineSpec?, folio: FurnitureLineSpec?) {
        self.runningHead = runningHead
        self.folio = folio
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
    private static let jq = 0.739_250_7
    private static let q = 0.711_44

    static let journalFinalDefaults = FinalPageFurniture(
        runningHead: FurnitureLineSpec(
            fontSizePt: 12 * jq,
            reference: .kihonTop,
            offsetMM: 9.5,
            insetLeftMM: 0,
            insetRightMM: 0,
            align: .center
        ),
        folio: FurnitureLineSpec(
            fontSizePt: 13 * q,
            reference: .kihonBottom,
            offsetMM: -13,
            insetLeftMM: 0,
            insetRightMM: 0,
            align: .center
        )
    )

    static let mathFinalDefaults = FinalPageFurniture(
        runningHead: FurnitureLineSpec(
            fontSizePt: 8.5,
            reference: .kihonTop,
            offsetMM: 4,
            insetLeftMM: 0,
            insetRightMM: 0,
            align: .center
        ),
        folio: FurnitureLineSpec(
            fontSizePt: 13 * q,
            reference: .kihonTop,
            offsetMM: 2,
            insetLeftMM: 0,
            insetRightMM: 0,
            align: .right
        )
    )

    static func furniture(from file: PageStyleFile?) -> PageFurnitureMode {
        guard let file else { return .none }
        switch file.furniture ?? "none" {
        case "finalRelative", "final":
            let when = FurnitureWhen(rawValue: file.when ?? "final") ?? .final
            return .whenTrim(when, FinalPageFurniture(
                runningHead: decodeLine(file.runningHead, defaultSource: .headingMarkOnPage),
                folio: decodeLine(file.folio, defaultSource: nil)
            ))
        default:
            return .none
        }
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

struct PageStyleFile: Decodable {
    var furniture: String?
    var when: String?
    var runningHeadSource: String?
    var runningHead: FurnitureLineFile?
    var folio: FurnitureLineFile?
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
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) {
        guard case .whenTrim(let when, let spec) = mode else { return }
        switch when {
        case .always: break
        case .final where trim != "final": return
        case .submission where trim != "submission": return
        default: break
        }

        if let rh = spec.runningHead, let text = runningHead, !text.isEmpty {
            placeLine(rh, text: text, frame: frame, measurer: measurer, role: .jpSans, into: &glyphs)
        }

        if let fo = spec.folio {
            placeLine(fo, text: "\(folio)", frame: frame, measurer: measurer, role: .latinRoman, into: &glyphs)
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