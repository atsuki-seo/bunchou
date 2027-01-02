import Foundation

public enum BandReference: String, Sendable {
    case marginTop
    case marginBottom
    case pageTop
    case pageBottom
    case pageLeft
    case pageRight
    case trimTop
    case trimBottom
    case trimLeft
    case trimRight
}

public struct PageBoxSet: Sendable, Equatable {
    public var mediaWidthPt: Double
    public var mediaHeightPt: Double
    public var trimWidthPt: Double
    public var trimHeightPt: Double
    public var bleedMM: Double

    public init(
        mediaWidthPt: Double,
        mediaHeightPt: Double,
        trimWidthPt: Double,
        trimHeightPt: Double,
        bleedMM: Double = 3
    ) {
        self.mediaWidthPt = mediaWidthPt
        self.mediaHeightPt = mediaHeightPt
        self.trimWidthPt = trimWidthPt
        self.trimHeightPt = trimHeightPt
        self.bleedMM = bleedMM
    }

    public var bleedPt: Double { bleedMM * Typesetter.mm }

    public var pdfContentOffsetPt: Double { bleedPt }

    public func pdfMediaBox() -> [Double] {
        let b = bleedPt
        return [0, 0, trimWidthPt + 2 * b, trimHeightPt + 2 * b]
    }

    public func pdfTrimBox() -> [Double] {
        let b = bleedPt
        return [b, b, b + trimWidthPt, b + trimHeightPt]
    }

    public func pdfBleedBox() -> [Double] {
        pdfMediaBox()
    }
}

public enum PageBoxSetResolve {
    public static func resolve(bundle: StyleBundle, trimMode: String) -> PageBoxSet {
        let trimPaper = trimMode == "final" ? bundle.finalTrim : bundle.submissionTrim
        let trim = PaperSize.points(for: trimPaper)
        return PageBoxSet(
            mediaWidthPt: bundle.pageWidthPt,
            mediaHeightPt: bundle.pageHeightPt,
            trimWidthPt: trim.width,
            trimHeightPt: trim.height,
            bleedMM: 3
        )
    }

    /// Submission keeps media-scale page-box anchors; final uses trim edges for `page*` references.
    public static func useTrimAnchorsForPageReferences(trimMode: String) -> Bool {
        trimMode == "final"
    }
}

public enum PageBandSlot: String, Sendable, CaseIterable {
    case topLeft = "top-left"
    case topCenter = "top-center"
    case topRight = "top-right"
    case bottomLeft = "bottom-left"
    case bottomCenter = "bottom-center"
    case bottomRight = "bottom-right"
}

public enum PageMasterName: String, Sendable, CaseIterable {
    case `default`
    case first
    case odd
    case even
    case recto
    case verso
}

public enum PageBinding: String, Sendable {
    case oneside
    case twoside
}

public enum FolioScope: String, Sendable {
    case body
    case sheet
}

public enum BandSource: Sendable, Equatable {
    case manuscript
    case folio(scope: FolioScope, start: Int, format: FolioFormat, streamId: String)
    case runningMark
    case none
}

public enum FolioFormat: String, Sendable {
    case arabic
    case roman
}

public struct BandLiteralInterpolationContext: Sendable {
    public var title: String?
    public var volume: String?
    public var issue: String?
    public var received: String?
    public var accepted: String?

    public init(title block: TitleBlock) {
        title = block.title
        volume = block.volume
        issue = block.issue
        received = block.received
        accepted = block.accepted
    }

    func resolve(_ literal: String) -> String {
        var out = ""
        var i = literal.startIndex
        while i < literal.endIndex {
            if literal[i] == "{", let close = literal[i...].firstIndex(of: "}") {
                let tokenStart = literal.index(after: i)
                let token = String(literal[tokenStart..<close])
                out += value(for: token) ?? ""
                i = literal.index(after: close)
            } else {
                out.append(literal[i])
                i = literal.index(after: i)
            }
        }
        return out
    }

    private func value(for token: String) -> String? {
        switch token {
        case "title": return title
        case "volume": return volume
        case "issue": return issue
        case "received": return received
        case "accepted": return accepted
        default: return nil
        }
    }
}

public enum BandLiteralInterpolation {
    private static let allowedTokens: Set<String> = ["title", "volume", "issue", "received", "accepted"]

    public static func validateTemplates(in literal: String) throws {
        var i = literal.startIndex
        while i < literal.endIndex {
            guard literal[i] == "{" else {
                i = literal.index(after: i)
                continue
            }
            guard let close = literal[i...].firstIndex(of: "}") else {
                throw ParseError.message("band literal `{` is missing a matching `}`")
            }
            let tokenStart = literal.index(after: i)
            let token = String(literal[tokenStart..<close])
            if token.isEmpty {
                throw ParseError.message("empty band placeholder `{}` is not allowed")
            }
            if !allowedTokens.contains(token) {
                throw ParseError.message("unknown band placeholder: {\(token)}")
            }
            i = literal.index(after: close)
        }
    }
}

public struct BandInset: Sendable, Equatable {
    public var leftMM: Double
    public var rightMM: Double

    public init(leftMM: Double = 0, rightMM: Double = 0) {
        self.leftMM = leftMM
        self.rightMM = rightMM
    }
}

public struct BandLineSpec: Sendable, Equatable {
    public var fontSizePt: Double
    public var reference: BandReference
    public var offsetMM: Double
    public var insetLeftMM: Double
    public var insetRightMM: Double
    public var align: TextAlign
    public var role: FontRole

    public init(
        fontSizePt: Double,
        reference: BandReference,
        offsetMM: Double,
        insetLeftMM: Double = 0,
        insetRightMM: Double = 0,
        align: TextAlign = .left,
        role: FontRole = .jpSerif
    ) {
        self.fontSizePt = fontSizePt
        self.reference = reference
        self.offsetMM = offsetMM
        self.insetLeftMM = insetLeftMM
        self.insetRightMM = insetRightMM
        self.align = align
        self.role = role
    }

    var inset: BandInset {
        BandInset(leftMM: insetLeftMM, rightMM: insetRightMM)
    }
}

public struct BandSlotSpec: Sendable, Equatable {
    public var fontSizePt: Double
    public var reference: BandReference
    public var offsetMM: Double
    public var inset: BandInset
    public var align: TextAlign
    public var role: FontRole
    public var source: BandSource

    public init(
        fontSizePt: Double,
        reference: BandReference,
        offsetMM: Double,
        inset: BandInset = BandInset(),
        align: TextAlign = .left,
        role: FontRole = .jpSerif,
        source: BandSource = .manuscript
    ) {
        self.fontSizePt = fontSizePt
        self.reference = reference
        self.offsetMM = offsetMM
        self.inset = inset
        self.align = align
        self.role = role
        self.source = source
    }

    func merging(_ patch: BandSlotSpecPartial) -> BandSlotSpec {
        BandSlotSpec(
            fontSizePt: patch.fontSizePt ?? fontSizePt,
            reference: patch.reference ?? reference,
            offsetMM: patch.offsetMM ?? offsetMM,
            inset: patch.inset ?? inset,
            align: patch.align ?? align,
            role: patch.role ?? role,
            source: patch.source ?? source
        )
    }
}

public struct BandSlotSpecPartial: Sendable, Equatable {
    var fontSizePt: Double?
    var reference: BandReference?
    var offsetMM: Double?
    var inset: BandInset?
    var align: TextAlign?
    var role: FontRole?
    var source: BandSource?
}

public struct PageMasterPatch: Sendable, Equatable {
    public var slotPatches: [PageBandSlot: BandSlotSpecPartial]
}

public struct PageBandGeometry: Sendable, Equatable {
    public var slots: [PageBandSlot: BandSlotSpec]
    public var pageMasters: [PageMasterName: PageMasterPatch]
    public var binding: PageBinding
    /// Distinct folio `streamId` → counting scope (from all slot and master-patch sources).
    public var folioStreamRegistry: [String: FolioScope]

    public init(
        slots: [PageBandSlot: BandSlotSpec] = [:],
        pageMasters: [PageMasterName: PageMasterPatch] = [:],
        binding: PageBinding = .oneside,
        folioStreamRegistry: [String: FolioScope] = [:]
    ) {
        self.slots = slots
        self.pageMasters = pageMasters
        self.binding = binding
        self.folioStreamRegistry = folioStreamRegistry
    }

    /// Extra body inset above the kihon bottom edge so margin-band furniture does not intersect ink.
    public func bodyFloorLiftForBottomBandsPt() -> Double {
        var lift = 0.0
        for (slot, spec) in slots where slot.rawValue.hasPrefix("bottom") {
            if case .none = spec.source { continue }
            let ink = spec.fontSizePt * 1.35
            let margin = spec.offsetMM * Typesetter.mm
            lift = max(lift, margin + ink)
        }
        return lift
    }
}

public struct PageBandLiteralKey: Hashable, Sendable {
    public var slot: PageBandSlot
    public var master: PageMasterName?
}

public struct KihonFrame: Sendable {
    public var left: Double
    public var right: Double
    public var top: Double
    public var bottom: Double
}

public struct PageBandFlushContext: Sendable {
    public var flushedSheetPageIndex: Int
    public var isFirstBodyFlush: Bool
    public var bodyFolioOrdinal: Int
    public var sheetFolioOrdinal: Int
    public var folioStreamOrdinals: [String: Int]
    public var binding: PageBinding
    /// Section mark at page shipout (TeX `\leftmark`-style: updated on `#` but visible from the next page).
    public var runningMark: String
}

private struct BandInsetFile: Decodable {
    var leftMM: Double?
    var rightMM: Double?
}

private struct BandSlotFile: Decodable {
    var fontSizePt: Double?
    var reference: String?
    var offsetMM: Double?
    var insetLeftMM: Double?
    var insetRightMM: Double?
    var inset: BandInsetFile?
    var align: String?
    var role: String?
    var source: BandSourceFile?
}

private enum BandSourceFile: Decodable {
    case string(String)
    case object(FolioSourceFile)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) {
            self = .string(s)
            return
        }
        self = .object(try container.decode(FolioSourceFile.self))
    }

    struct FolioSourceFile: Decodable {
        var kind: String?
        var scope: String?
        var start: Int?
        var format: String?
        var streamId: String?
    }
}

enum PageStyleDecode {
    static func bands(from value: Any?, fileName: String = "<pageStyle>") throws -> PageBandGeometry {
        guard let value else { return PageBandGeometry() }
        guard let dict = value as? [String: Any] else {
            throw DocumentClassSchema.reject(fileName, key: "pageStyle")
        }
        if let bad = dict.keys.first(where: { !["binding", "slots", "pageMasters"].contains($0) }) {
            throw DocumentClassSchema.reject(fileName, key: "pageStyle.\(bad)")
        }
        let decoder = JSONDecoder()

        var slots: [PageBandSlot: BandSlotSpec] = [:]
        if let rawSlots = dict["slots"] {
            guard let slotMap = rawSlots as? [String: Any] else {
                throw DocumentClassSchema.reject(fileName, key: "pageStyle.slots")
            }
            for (key, slotValue) in slotMap {
                guard let slot = PageBandSlot(rawValue: key) else {
                    throw DocumentClassSchema.reject(fileName, key: "pageStyle.slots.\(key)")
                }
                guard JSONSerialization.isValidJSONObject(slotValue),
                      let slotData = try? JSONSerialization.data(withJSONObject: slotValue),
                      let slotFile = try? decoder.decode(BandSlotFile.self, from: slotData),
                      let spec = try decodeSlot(slotFile, slot: slot, fileName: fileName, path: "pageStyle.slots.\(key)") else {
                    throw DocumentClassSchema.reject(fileName, key: "pageStyle.slots.\(key)")
                }
                slots[slot] = spec
            }
        }

        var pageMasters: [PageMasterName: PageMasterPatch] = [:]
        if let rawMasters = dict["pageMasters"] {
            guard let masterMap = rawMasters as? [String: Any] else {
                throw DocumentClassSchema.reject(fileName, key: "pageStyle.pageMasters")
            }
            for (key, masterValue) in masterMap {
                guard let master = PageMasterName(rawValue: key) else {
                    throw DocumentClassSchema.reject(fileName, key: "pageStyle.pageMasters.\(key)")
                }
                guard let masterDict = masterValue as? [String: Any],
                      let slotsDict = masterDict["slots"] as? [String: Any] else {
                    throw DocumentClassSchema.reject(fileName, key: "pageStyle.pageMasters.\(key)")
                }
                var patchSlots: [PageBandSlot: BandSlotSpecPartial] = [:]
                for (slotKey, slotValue) in slotsDict {
                    guard let slot = PageBandSlot(rawValue: slotKey) else {
                        throw DocumentClassSchema.reject(fileName, key: "pageStyle.pageMasters.\(key).slots.\(slotKey)")
                    }
                    guard JSONSerialization.isValidJSONObject(slotValue),
                          let slotData = try? JSONSerialization.data(withJSONObject: slotValue),
                          let slotFile = try? decoder.decode(BandSlotFile.self, from: slotData),
                          let partial = try decodeSlotPartial(
                            slotFile,
                            slot: slot,
                            fileName: fileName,
                            path: "pageStyle.pageMasters.\(key).slots.\(slotKey)"
                          ) else {
                        throw DocumentClassSchema.reject(fileName, key: "pageStyle.pageMasters.\(key).slots.\(slotKey)")
                    }
                    patchSlots[slot] = partial
                }
                pageMasters[master] = PageMasterPatch(slotPatches: patchSlots)
            }
        }

        let binding: PageBinding
        if let raw = dict["binding"] {
            guard let text = raw as? String, let parsed = PageBinding(rawValue: text) else {
                throw DocumentClassSchema.reject(fileName, key: "pageStyle.binding", value: raw as? String)
            }
            binding = parsed
        } else {
            binding = .oneside
        }

        guard let folioStreamRegistry = collectFolioStreamRegistry(slots: slots, pageMasters: pageMasters) else {
            throw DocumentClassSchema.reject(fileName, key: "pageStyle.slots.source.streamId")
        }
        return PageBandGeometry(
            slots: slots,
            pageMasters: pageMasters,
            binding: binding,
            folioStreamRegistry: folioStreamRegistry
        )
    }

    static func collectFolioStreamRegistry(
        slots: [PageBandSlot: BandSlotSpec],
        pageMasters: [PageMasterName: PageMasterPatch]
    ) -> [String: FolioScope]? {
        var registry: [String: FolioScope] = [:]
        func register(_ source: BandSource) -> Bool {
            guard case .folio(let scope, _, _, let streamId) = source else { return true }
            if let existing = registry[streamId], existing != scope { return false }
            registry[streamId] = scope
            return true
        }
        for spec in slots.values where !register(spec.source) { return nil }
        for patch in pageMasters.values {
            for partial in patch.slotPatches.values {
                if let source = partial.source, !register(source) { return nil }
            }
        }
        return registry
    }

    static func defaultSlotSpec(for slot: PageBandSlot) -> BandSlotSpec {
        let ref: BandReference = slot.rawValue.hasPrefix("top") ? .marginTop : .marginBottom
        return BandSlotSpec(fontSizePt: 9, reference: ref, offsetMM: 0)
    }

    private static func decodeInset(_ file: BandSlotFile) -> BandInset {
        if let inset = file.inset {
            return BandInset(leftMM: inset.leftMM ?? 0, rightMM: inset.rightMM ?? 0)
        }
        return BandInset(leftMM: file.insetLeftMM ?? 0, rightMM: file.insetRightMM ?? 0)
    }

    private static func decodeSource(_ file: BandSlotFile, fileName: String, path: String) throws -> BandSource? {
        guard let source = file.source else { return nil }
        switch source {
        case .string(let s):
            switch s {
            case "static": return .manuscript
            case "folio": return .folio(scope: .body, start: 1, format: .arabic, streamId: FolioScope.body.rawValue)
            case "runningMark": return .runningMark
            case "none": return BandSource.none
            default:
                throw DocumentClassSchema.reject(fileName, key: "\(path).source", value: s)
            }
        case .object(let o):
            switch o.kind {
            case "folio":
                let scope: FolioScope
                if let raw = o.scope {
                    guard let parsed = FolioScope(rawValue: raw) else {
                        throw DocumentClassSchema.reject(fileName, key: "\(path).source.scope", value: raw)
                    }
                    scope = parsed
                } else {
                    scope = .body
                }
                let start = o.start ?? 1
                let format: FolioFormat
                if let raw = o.format {
                    guard let parsed = FolioFormat(rawValue: raw) else {
                        throw DocumentClassSchema.reject(fileName, key: "\(path).source.format", value: raw)
                    }
                    format = parsed
                } else {
                    format = .arabic
                }
                let streamId = o.streamId ?? scope.rawValue
                return .folio(scope: scope, start: start, format: format, streamId: streamId)
            case "runningMark":
                return .runningMark
            default:
                throw DocumentClassSchema.reject(fileName, key: "\(path).source.kind", value: o.kind)
            }
        }
    }

    private static func decodeSlot(
        _ file: BandSlotFile,
        slot: PageBandSlot,
        fileName: String,
        path: String
    ) throws -> BandSlotSpec? {
        guard let partial = try decodeSlotPartial(file, slot: slot, fileName: fileName, path: path) else { return nil }
        return defaultSlotSpec(for: slot).merging(partial)
    }

    private static func decodeSlotPartial(
        _ file: BandSlotFile,
        slot: PageBandSlot,
        fileName: String,
        path: String
    ) throws -> BandSlotSpecPartial? {
        _ = slot
        let ref: BandReference?
        if let raw = file.reference {
            guard let parsed = BandReference(rawValue: raw) else {
                throw DocumentClassSchema.reject(fileName, key: "\(path).reference", value: raw)
            }
            ref = parsed
        } else {
            ref = nil
        }
        return BandSlotSpecPartial(
            fontSizePt: file.fontSizePt,
            reference: ref,
            offsetMM: file.offsetMM,
            inset: (file.inset != nil || file.insetLeftMM != nil || file.insetRightMM != nil) ? decodeInset(file) : nil,
            align: try decodedAlign(file.align, fileName: fileName, path: path),
            role: try decodedRole(file.role, fileName: fileName, path: path),
            source: try decodeSource(file, fileName: fileName, path: path)
        )
    }

    private static func decodedAlign(_ raw: String?, fileName: String, path: String) throws -> TextAlign? {
        guard let raw else { return nil }
        return try decodeAlign(raw, fileName: fileName, path: path)
    }

    private static func decodedRole(_ raw: String?, fileName: String, path: String) throws -> FontRole? {
        guard let raw else { return nil }
        return try decodeFontRole(raw, fileName: fileName, path: path)
    }

    static func decodeAlign(_ raw: String, fileName: String, path: String) throws -> TextAlign {
        switch raw {
        case "center": return .center
        case "right": return .right
        case "left": return .left
        default:
            throw DocumentClassSchema.reject(fileName, key: "\(path).align", value: raw)
        }
    }

    static func decodeFontRole(_ raw: String, fileName: String, path: String) throws -> FontRole {
        switch raw {
        case "jpSans": return .jpSans
        case "latinRoman": return .latinRoman
        case "latinBold": return .latinBold
        case "mono": return .mono
        case "jpSerif": return .jpSerif
        default:
            throw DocumentClassSchema.reject(fileName, key: "\(path).role", value: raw)
        }
    }
}

enum PageBand {
    static func emit(
        geometry: PageBandGeometry,
        frame: KihonFrame,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool,
        blockProgression: BlockProgression = .horizontal,
        bandLiterals: [PageBandLiteralKey: String],
        interpolation: BandLiteralInterpolationContext,
        context: PageBandFlushContext,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) {
        _ = blockProgression
        guard !geometry.slots.isEmpty || !geometry.pageMasters.isEmpty else { return }

        let master = resolveMaster(geometry: geometry, context: context)
        let mergedSlots = mergeSlots(base: geometry.slots, master: master, geometry: geometry, context: context)

        for slot in PageBandSlot.allCases {
            guard let spec = mergedSlots[slot] else { continue }
            let text = resolveSlotText(
                spec: spec,
                slot: slot,
                master: master,
                bandLiterals: bandLiterals,
                interpolation: interpolation,
                context: context
            )
            guard let text, !text.isEmpty else { continue }
            placeSlot(
                spec,
                text: text,
                slot: slot,
                frame: frame,
                pageBoxes: pageBoxes,
                trimIsFinal: trimIsFinal,
                measurer: measurer,
                into: &glyphs
            )
        }
    }

    static func resolveMaster(geometry: PageBandGeometry, context: PageBandFlushContext) -> PageMasterName? {
        let masters = geometry.pageMasters
        if context.isFirstBodyFlush, masters[.first] != nil { return .first }
        if geometry.binding == .twoside {
            let spread: PageMasterName = context.flushedSheetPageIndex == 1 ? .recto : (context.flushedSheetPageIndex.isMultiple(of: 2) ? .verso : .recto)
            if masters[spread] != nil { return spread }
        }
        let parity: PageMasterName = context.flushedSheetPageIndex.isMultiple(of: 2) ? .even : .odd
        if masters[parity] != nil { return parity }
        if masters[.default] != nil { return .default }
        return nil
    }

    private static func mergeSlots(
        base: [PageBandSlot: BandSlotSpec],
        master: PageMasterName?,
        geometry: PageBandGeometry,
        context: PageBandFlushContext
    ) -> [PageBandSlot: BandSlotSpec] {
        guard let master, let patch = geometry.pageMasters[master] else { return base }
        var out = base
        for (slot, partial) in patch.slotPatches {
            let existing = out[slot] ?? PageStyleDecode.defaultSlotSpec(for: slot)
            out[slot] = existing.merging(partial)
        }
        _ = context
        return out
    }

    static func resolveSlotText(
        spec: BandSlotSpec,
        slot: PageBandSlot,
        master: PageMasterName?,
        bandLiterals: [PageBandLiteralKey: String],
        interpolation: BandLiteralInterpolationContext,
        context: PageBandFlushContext
    ) -> String? {
        switch spec.source {
        case .none:
            return nil
        case .folio(_, let start, let format, let streamId):
            let ordinal = context.folioStreamOrdinals[streamId] ?? 0
            guard ordinal > 0 else { return nil }
            let value = start + (ordinal - 1)
            return formatFolioValue(value, format: format)
        case .runningMark:
            let t = context.runningMark.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        case .manuscript:
            let raw: String?
            if let master, let t = bandLiterals[PageBandLiteralKey(slot: slot, master: master)] { raw = t }
            else if let t = bandLiterals[PageBandLiteralKey(slot: slot, master: .default)] { raw = t }
            else if let t = bandLiterals[PageBandLiteralKey(slot: slot, master: nil)] { raw = t }
            else { raw = nil }
            guard let raw else { return nil }
            return interpolation.resolve(raw)
        }
    }

    static func formatFolioValue(_ value: Int, format: FolioFormat) -> String {
        switch format {
        case .arabic: return String(value)
        case .roman: return folioRoman(value)
        }
    }

    static func formatFolio(scope: FolioScope, start: Int, streamId: String, format: FolioFormat, context: PageBandFlushContext) -> String? {
        let ordinal = context.folioStreamOrdinals[streamId] ?? (scope == .body ? context.bodyFolioOrdinal : context.sheetFolioOrdinal)
        guard ordinal > 0 else { return nil }
        return formatFolioValue(start + (ordinal - 1), format: format)
    }

    private static func folioRoman(_ value: Int) -> String {
        guard value > 0 else { return "" }
        let pairs: [(Int, String)] = [
            (1000, "m"), (900, "cm"), (500, "d"), (400, "cd"),
            (100, "c"), (90, "xc"), (50, "l"), (40, "xl"),
            (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i"),
        ]
        var n = value
        var out = ""
        for (amount, numeral) in pairs {
            while n >= amount {
                out += numeral
                n -= amount
            }
        }
        return out
    }

    private static func placeSlot(
        _ spec: BandSlotSpec,
        text: String,
        slot: PageBandSlot,
        frame: KihonFrame,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) {
        let line = BandLineSpec(
            fontSizePt: spec.fontSizePt,
            reference: spec.reference,
            offsetMM: spec.offsetMM,
            insetLeftMM: spec.inset.leftMM,
            insetRightMM: spec.inset.rightMM,
            align: spec.align,
            role: spec.role
        )
        placeLine(
            line,
            text: text,
            frame: frame,
            pageBoxes: pageBoxes,
            trimIsFinal: trimIsFinal,
            column: slotColumn(slot),
            measurer: measurer,
            into: &glyphs
        )
    }

    private static func pageReferenceSize(
        reference: BandReference,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool
    ) -> (width: Double, height: Double) {
        switch reference {
        case .trimTop, .trimBottom, .trimLeft, .trimRight:
            return (pageBoxes.trimWidthPt, pageBoxes.trimHeightPt)
        case .pageTop, .pageBottom, .pageLeft, .pageRight:
            if trimIsFinal {
                return (pageBoxes.trimWidthPt, pageBoxes.trimHeightPt)
            }
            return (pageBoxes.mediaWidthPt, pageBoxes.mediaHeightPt)
        default:
            return (pageBoxes.trimWidthPt, pageBoxes.trimHeightPt)
        }
    }

    private static func slotColumn(_ slot: PageBandSlot) -> Int {
        switch slot {
        case .topLeft, .bottomLeft: return 0
        case .topCenter, .bottomCenter: return 1
        case .topRight, .bottomRight: return 2
        }
    }

    private static func horizontalBox(
        frame: KihonFrame,
        inset: BandInset,
        column: Int?
    ) -> (left: Double, right: Double) {
        let innerL = frame.left + inset.leftMM * Typesetter.mm
        let innerR = frame.right - inset.rightMM * Typesetter.mm
        guard let column else { return (innerL, innerR) }
        let span = innerR - innerL
        let third = span / 3
        let left = innerL + third * Double(column)
        return (left, left + third)
    }

    private static func anchorY(
        reference: BandReference,
        frame: KihonFrame,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool,
        offsetMM: Double
    ) -> Double {
        let pageH = pageReferenceSize(reference: reference, pageBoxes: pageBoxes, trimIsFinal: trimIsFinal).height
        let anchorY: Double
        switch reference {
        case .marginTop:
            anchorY = frame.top
            return anchorY + offsetMM * Typesetter.mm
        case .marginBottom:
            anchorY = frame.bottom
            // Positive offsetMM moves from kihon edge into the bottom margin (away from sheet center).
            return anchorY - offsetMM * Typesetter.mm
        case .pageTop, .trimTop: return pageH - offsetMM * Typesetter.mm
        case .pageBottom, .trimBottom: return offsetMM * Typesetter.mm
        case .pageLeft, .pageRight, .trimLeft, .trimRight:
            anchorY = frame.top
        }
        return anchorY + offsetMM * Typesetter.mm
    }

    private static func placeLine(
        _ spec: BandLineSpec,
        text: String,
        frame: KihonFrame,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool,
        column: Int?,
        measurer: TextMeasuring,
        into glyphs: inout [PlacedGlyph]
    ) {
        let inset = BandInset(leftMM: spec.insetLeftMM, rightMM: spec.insetRightMM)
        let pageSize = pageReferenceSize(reference: spec.reference, pageBoxes: pageBoxes, trimIsFinal: trimIsFinal)
        let pageW = pageSize.width
        let y = anchorY(reference: spec.reference, frame: frame, pageBoxes: pageBoxes, trimIsFinal: trimIsFinal, offsetMM: spec.offsetMM)
        let box = horizontalBox(frame: frame, inset: inset, column: column)
        let boxL = box.left
        let boxR = box.right
        let w = Typesetter.width(of: text, size: spec.fontSizePt, measurer: measurer, role: spec.role)
        var x = boxL
        switch spec.reference {
        case .pageLeft, .trimLeft:
            x = pageW * 0 + spec.offsetMM * Typesetter.mm
            switch spec.align {
            case .center: x = x + w / 2
            case .right: x = x + w
            default: break
            }
        case .pageRight, .trimRight:
            x = pageW - spec.offsetMM * Typesetter.mm - w
            switch spec.align {
            case .center: x = pageW - spec.offsetMM * Typesetter.mm - w / 2
            case .left: x = pageW - spec.offsetMM * Typesetter.mm
            default: break
            }
        default:
            switch spec.align {
            case .center: x = boxL + max(0, (boxR - boxL - w) / 2)
            case .right: x = boxR - w
            default: break
            }
        }
        Typesetter.place(text, x: x, y: y, size: spec.fontSizePt, measurer: measurer, role: spec.role, into: &glyphs)
    }
}