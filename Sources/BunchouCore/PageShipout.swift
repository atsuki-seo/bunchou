import Foundation

/// Folio counters and page-band shipout shared by both block progressions.
struct PageShipout {
    var flushedSheetPageIndex = 0
    var bodyFolioOrdinal = 0
    var sheetFolioOrdinal = 0
    var folioStreamOrdinals: [String: Int] = [:]
    var bodyFlushCount = 0
    var runningMarkLive = ""
    var runningMarkForShipout = ""

    init(runningTitle: String?) {
        if let raw = runningTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            runningMarkLive = raw
        }
    }

    mutating func flush(
        pages: inout [PlacedPage],
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill],
        images: inout [PlacedImage],
        bodyLayoutStarted: Bool,
        folioRegistry: [String: FolioScope],
        binding: PageBinding,
        geometry: PageBandGeometry,
        frame: KihonFrame,
        pageBoxes: PageBoxSet,
        trimIsFinal: Bool,
        blockProgression: BlockProgression,
        bandLiterals: [PageBandLiteralKey: String],
        interpolation: BandLiteralInterpolationContext,
        measurer: TextMeasuring
    ) {
        flushedSheetPageIndex += 1
        var isFirstBodyFlush = false
        if folioRegistry.isEmpty {
            sheetFolioOrdinal += 1
            if bodyLayoutStarted {
                bodyFolioOrdinal += 1
                isFirstBodyFlush = bodyFlushCount == 0
                bodyFlushCount += 1
            }
        } else {
            for (streamId, scope) in folioRegistry {
                let counts = scope == .sheet || (scope == .body && bodyLayoutStarted)
                if counts {
                    folioStreamOrdinals[streamId, default: 0] += 1
                }
            }
            sheetFolioOrdinal = folioStreamOrdinals[FolioScope.sheet.rawValue] ?? sheetFolioOrdinal
            if bodyLayoutStarted {
                bodyFolioOrdinal = folioStreamOrdinals[FolioScope.body.rawValue] ?? bodyFolioOrdinal
                isFirstBodyFlush = bodyFlushCount == 0
                bodyFlushCount += 1
            }
        }
        let bandContext = PageBandFlushContext(
            flushedSheetPageIndex: flushedSheetPageIndex,
            isFirstBodyFlush: isFirstBodyFlush,
            bodyFolioOrdinal: bodyFolioOrdinal,
            sheetFolioOrdinal: sheetFolioOrdinal,
            folioStreamOrdinals: folioStreamOrdinals,
            binding: binding,
            runningMark: runningMarkForShipout
        )
        PageBand.emit(
            geometry: geometry,
            frame: frame,
            pageBoxes: pageBoxes,
            trimIsFinal: trimIsFinal,
            blockProgression: blockProgression,
            bandLiterals: bandLiterals,
            interpolation: interpolation,
            context: bandContext,
            measurer: measurer,
            into: &glyphs
        )
        pages.append(PlacedPage(glyphs: glyphs, rules: rules, fills: fills, images: images))
        glyphs = []
        rules = []
        fills = []
        images = []
        runningMarkForShipout = runningMarkLive
    }
}
