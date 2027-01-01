import Foundation

public struct PlacementSpecifier: Sendable, Equatable {
    public var here: Bool
    public var top: Bool
    public var bottom: Bool
    public var page: Bool

    public init(here: Bool, top: Bool, bottom: Bool, page: Bool) {
        self.here = here
        self.top = top
        self.bottom = bottom
        self.page = page
    }

    public static let tbp = PlacementSpecifier(here: false, top: true, bottom: true, page: true)
    public static let htbp = PlacementSpecifier(here: true, top: true, bottom: true, page: true)
    public static let topOnly = PlacementSpecifier(here: false, top: true, bottom: false, page: false)

    public static func parse(_ raw: String?) -> PlacementSpecifier? {
        guard let raw else { return nil }
        let letters = raw.lowercased().filter { "htbp".contains($0) }
        guard !letters.isEmpty else { return nil }
        return PlacementSpecifier(
            here: letters.contains("h"),
            top: letters.contains("t"),
            bottom: letters.contains("b"),
            page: letters.contains("p")
        )
    }

    public func restrictingHere(_ allowed: Bool) -> PlacementSpecifier {
        var copy = self
        if !allowed { copy.here = false }
        if !copy.here && !copy.top && !copy.bottom && !copy.page {
            copy.top = true
            copy.bottom = true
        }
        return copy
    }

    public func intersection(_ other: PlacementSpecifier) -> PlacementSpecifier {
        PlacementSpecifier(
            here: here && other.here,
            top: top && other.top,
            bottom: bottom && other.bottom,
            page: page && other.page
        ).restrictingHere(true)
    }
}

public struct FloatHouseStyle: Sendable, Equatable {
    public var figureCaption: CaptionSide
    public var tableCaption: CaptionSide
    public var figurePlacement: PlacementSpecifier
    public var tablePlacement: PlacementSpecifier
    public var spanningPlacement: PlacementSpecifier
    public var figureAllowsHere: Bool

    public init(
        figureCaption: CaptionSide,
        tableCaption: CaptionSide,
        figurePlacement: PlacementSpecifier,
        tablePlacement: PlacementSpecifier,
        spanningPlacement: PlacementSpecifier,
        figureAllowsHere: Bool
    ) {
        self.figureCaption = figureCaption
        self.tableCaption = tableCaption
        self.figurePlacement = figurePlacement
        self.tablePlacement = tablePlacement
        self.spanningPlacement = spanningPlacement
        self.figureAllowsHere = figureAllowsHere
    }

    /// UA / generic article: figures may sit here; captions follow the journal sides.
    public static let generic = FloatHouseStyle(
        figureCaption: .below,
        tableCaption: .above,
        figurePlacement: .htbp,
        tablePlacement: .tbp,
        spanningPlacement: .topOnly,
        figureAllowsHere: true
    )

    /// IPSJ journal: figures have no `h`; spanning floats go to the page top.
    public static let ipsjJournal = FloatHouseStyle(
        figureCaption: .below,
        tableCaption: .above,
        figurePlacement: .tbp,
        tablePlacement: .tbp,
        spanningPlacement: .topOnly,
        figureAllowsHere: false
    )

    public func allowedAreas(kind: FloatKind, span: Bool, manuscript: PlacementSpecifier?) -> PlacementSpecifier {
        if span {
            return spanningPlacement
        }
        let house = kind == .figure ? figurePlacement : tablePlacement
        let requested = manuscript ?? house
        let allowedHere = kind == .figure ? figureAllowsHere && house.here : house.here
        return requested.restrictingHere(allowedHere).intersection(
            house.restrictingHere(allowedHere)
        )
    }
}

public enum FloatKind: String, Sendable, Equatable {
    case figure
    case table
}

enum FloatHouseStyleDecode {
    static func load(_ raw: Any?, fileName: String) throws -> FloatHouseStyle {
        guard let raw else { return .generic }
        guard let dict = raw as? [String: Any] else {
            throw DocumentClassSchema.reject(fileName, key: "floats")
        }
        let figureCaption = try caption(dict["figureCaption"], key: "floats.figureCaption", fallback: .below, fileName: fileName)
        let tableCaption = try caption(dict["tableCaption"], key: "floats.tableCaption", fallback: .above, fileName: fileName)
        let figurePlacement = try placement(dict["figurePlacement"], key: "floats.figurePlacement", fallback: .htbp, fileName: fileName)
        let tablePlacement = try placement(dict["tablePlacement"], key: "floats.tablePlacement", fallback: .tbp, fileName: fileName)
        let spanningPlacement = try placement(dict["spanningPlacement"], key: "floats.spanningPlacement", fallback: .topOnly, fileName: fileName)
        let figureAllowsHere: Bool
        if let flag = dict["figureAllowsHere"] as? Bool {
            figureAllowsHere = flag
        } else if dict["figureAllowsHere"] != nil {
            throw DocumentClassSchema.reject(fileName, key: "floats.figureAllowsHere")
        } else {
            figureAllowsHere = figurePlacement.here
        }
        return FloatHouseStyle(
            figureCaption: figureCaption,
            tableCaption: tableCaption,
            figurePlacement: figurePlacement.restrictingHere(figureAllowsHere),
            tablePlacement: tablePlacement,
            spanningPlacement: spanningPlacement,
            figureAllowsHere: figureAllowsHere
        )
    }

    private static func caption(
        _ raw: Any?,
        key: String,
        fallback: CaptionSide,
        fileName: String
    ) throws -> CaptionSide {
        guard let raw else { return fallback }
        guard let text = string(raw), let side = CaptionSide(rawValue: text) else {
            throw DocumentClassSchema.reject(fileName, key: key, value: string(raw))
        }
        return side
    }

    private static func placement(
        _ raw: Any?,
        key: String,
        fallback: PlacementSpecifier,
        fileName: String
    ) throws -> PlacementSpecifier {
        guard let raw else { return fallback }
        guard let text = string(raw), let parsed = PlacementSpecifier.parse(text) else {
            throw DocumentClassSchema.reject(fileName, key: key, value: string(raw))
        }
        return parsed
    }

    private static func string(_ raw: Any?) -> String? {
        (raw as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
