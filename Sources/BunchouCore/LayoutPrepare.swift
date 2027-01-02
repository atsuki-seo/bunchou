import Foundation

/// Resolved manuscript, class bundle, and page geometry for one layout pass.
struct LayoutPrepare {
    var manuscript: Manuscript
    var bundle: StyleBundle
    var setup: PageSetup
    var pageBoxes: PageBoxSet
    var trimIsFinal: Bool
    var pageW: Double
    var pageH: Double
    var left: Double
    var right: Double
    var top: Double
    var bottom: Double
    var cols: Int
    var gap: Double
    var colW: Double
    var fontSize: Double
    var lineH: Double
    var defaultHeadingSize: Double
    var textProfile: TextLayoutProfile
    var hyphenOpts: EnglishHyphenator.Options
    var kihon: KihonFrame
    var constants: MathConstants
    var noteReserve: Double
    var bottomBandLift: Double

    static func make(
        _ ms: Manuscript,
        fonts: FontSetMeasurer?,
        options: LayoutOptions,
        styles: StyleCatalog,
        logHyphenSource: Bool
    ) throws -> LayoutPrepare {
        let numbered = try RefResolver.resolveFigurePaths(try RefResolver.resolve(ms, styles: styles))
        guard let bundle = styles.resolvedBundle(for: numbered.setup.style) else {
            let label = numbered.setup.style.trimmingCharacters(in: .whitespaces)
            throw ParseError.message(label.isEmpty ? "missing style" : "unknown style: \(label)")
        }
        let body = bundle.body
        var setup = numbered.setup
        if let v = options.paper { setup.paper = v }
        if let v = options.columns { setup.columns = v }
        if let v = options.marginTopMM { setup.marginTopMM = v }
        if let v = options.marginBottomMM { setup.marginBottomMM = v }
        if let v = options.marginLeftMM { setup.marginLeftMM = v }
        if let v = options.marginRightMM { setup.marginRightMM = v }
        if let v = options.columnGapMM { setup.columnGapMM = v }

        let pageBoxes = PageBoxSetResolve.resolve(bundle: bundle, trimMode: setup.trim)
        let trimIsFinal = PageBoxSetResolve.useTrimAnchorsForPageReferences(trimMode: setup.trim)
        let pageW = pageBoxes.trimWidthPt
        let pageH = pageBoxes.trimHeightPt
        let left = setup.marginLeftMM * Typesetter.mm
        var right = pageW - setup.marginRightMM * Typesetter.mm
        let top = pageH - setup.marginTopMM * Typesetter.mm
        var bottom = setup.marginBottomMM * Typesetter.mm
        let cols = max(1, setup.columns)
        let gap = setup.columnGapMM * Typesetter.mm
        var colW = (right - left - gap * Double(cols - 1)) / Double(cols)
        let fontSize = setup.fontSize ?? body.fontSize
        let lineH = setup.lineHeight ?? body.lineHeight
        let ink = fontSize * 1.08
        if ink >= lineH {
            throw ParseError.message("ink height is not below line height")
        }
        let defaultHeadingSize = bundle.headingLevel1SizePt ?? (body.fontSize * 1.15)
        let textProfile = setup.textLayoutProfile
        if textProfile != .western {
            if setup.blockProgression == .vertical {
                let snapped = Self.integerEmMeasure(top - bottom, fontSize: fontSize)
                bottom = top - snapped
            } else {
                colW = Self.integerEmMeasure(colW, fontSize: fontSize)
                right = left + colW * Double(cols) + gap * Double(cols - 1)
            }
        }
        let hyphenOpts: EnglishHyphenator.Options = {
            guard setup.hyphenationEnabled, textProfile != .jlreq else { return .off }
            if ProcessInfo.processInfo.environment["BUNCHOU_HYPHENATION"] == "0" {
                return .off
            }
            if logHyphenSource {
                EnglishHyphenator.logSourceOnce()
            }
            return EnglishHyphenator.Options(enabled: true)
        }()
        let kihon = KihonFrame(left: left, right: right, top: top, bottom: bottom)
        let mathMeasurer = fonts?.measurer(.math)
        let fallbackMath = mathMeasurer == nil ? FontLocator.defaultSet()?.face(.math) : nil
        let constants = try MathTableLoader.load(
            fontPath: mathMeasurer?.path ?? fallbackMath?.path ?? "",
            faceIndex: mathMeasurer?.faceIndex ?? fallbackMath?.faceIndex ?? 0
        )
        return LayoutPrepare(
            manuscript: numbered,
            bundle: bundle,
            setup: setup,
            pageBoxes: pageBoxes,
            trimIsFinal: trimIsFinal,
            pageW: pageW,
            pageH: pageH,
            left: left,
            right: right,
            top: top,
            bottom: bottom,
            cols: cols,
            gap: gap,
            colW: colW,
            fontSize: fontSize,
            lineH: lineH,
            defaultHeadingSize: defaultHeadingSize,
            textProfile: textProfile,
            hyphenOpts: hyphenOpts,
            kihon: kihon,
            constants: constants,
            noteReserve: Double(numbered.footnotes.count) * 12,
            bottomBandLift: bundle.pageBands.bodyFloorLiftForBottomBandsPt()
        )
    }

    /// JLREQ kihon-hanmen line length is an integer multiple of the body em.
    static func integerEmMeasure(_ measure: Double, fontSize: Double) -> Double {
        guard fontSize > 0 else { return measure }
        let chars = floor(measure / fontSize + 1e-9)
        guard chars >= 1 else { return measure }
        return chars * fontSize
    }
}
