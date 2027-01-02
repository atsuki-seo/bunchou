import Foundation

enum FigureMeasure {
    static let mmToPt = 72.0 / 25.4

    static func parseWidth(_ raw: String?) -> FigureWidthSpec {
        guard let raw else { return .unspecified }
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t.isEmpty { return .unspecified }
        if t == "columnwidth" || t == "column" || t == "\\columnwidth" { return .columnWidth }
        if t == "textwidth" || t == "text" || t == "\\textwidth" { return .textWidth }
        if let pt = lengthPt(t) { return .points(pt) }
        return .unspecified
    }

    static func parseHeightPt(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        return lengthPt(raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    static func parseAspect(_ raw: String?) -> Double? {
        guard let raw, let value = Double(raw.trimmingCharacters(in: .whitespacesAndNewlines)), value > 0, value.isFinite else {
            return nil
        }
        return value
    }

    static func lengthPt(_ raw: String) -> Double? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t.hasSuffix("mm"), let n = Double(t.dropLast(2).trimmingCharacters(in: .whitespaces)), n > 0 {
            return n * mmToPt
        }
        if t.hasSuffix("pt"), let n = Double(t.dropLast(2).trimmingCharacters(in: .whitespaces)), n > 0 {
            return n
        }
        if let n = Double(t), n > 0 { return n }
        return nil
    }

    static func rasterBox(
        figure: FigureBlock,
        columnWidth: Double,
        textWidth: Double
    ) throws -> LayoutBox {
        let avail = figure.span ? textWidth : columnWidth
        let px = ImageMetrics.pixels(of: figure.path)
        if ImageMetrics.isPDF(figure.path), px == nil {
            throw ParseError.message("cannot read PDF figure size: \(figure.path)")
        }
        let naturalW = px.map { Double($0.width) }
        let naturalH = px.map { Double($0.height) }
        let naturalAspect: Double = {
            if let naturalW, let naturalH, naturalW > 0 { return naturalH / naturalW }
            return 0.5
        }()
        let aspect = figure.aspect ?? naturalAspect
        var width = resolvedWidth(
            spec: figure.width,
            natural: ImageMetrics.isPDF(figure.path) ? naturalW : nil,
            columnWidth: columnWidth,
            textWidth: textWidth,
            available: avail
        )
        var height: Double
        if let specified = figure.heightPt {
            height = specified
            if figure.width == .unspecified, aspect > 0 {
                width = min(avail, height / aspect)
            }
        } else {
            height = width * aspect
        }
        if width > avail, width > 0 {
            let scale = avail / width
            width = avail
            height *= scale
        }
        return LayoutBox(
            width: max(width, 1),
            height: max(height, 1),
            depth: 0,
            span: figure.span,
            content: .raster(path: figure.path)
        )
    }

    static func drawingBox(
        math: MathBox,
        figure: FigureBlock,
        columnWidth: Double,
        textWidth: Double
    ) -> LayoutBox {
        let avail = figure.span ? textWidth : columnWidth
        let naturalW = max(math.width, 1)
        let naturalH = max(math.height + math.depth, 1)
        let naturalAspect = naturalH / naturalW
        let aspect = figure.aspect ?? naturalAspect
        var width = resolvedWidth(
            spec: figure.width,
            natural: naturalW,
            columnWidth: columnWidth,
            textWidth: textWidth,
            available: avail
        )
        var height: Double
        var depth: Double
        if let specified = figure.heightPt {
            height = specified
            depth = 0
            if figure.width == .unspecified, aspect > 0 {
                width = min(avail, height / aspect)
            }
        } else {
            let scale = width / naturalW
            height = math.height * scale
            depth = math.depth * scale
        }
        if width > avail, width > 0 {
            let scale = avail / width
            width = avail
            height *= scale
            depth *= scale
        }
        let scale = naturalW > 0 ? width / naturalW : 1
        return LayoutBox(
            width: max(width, 1),
            height: max(height, 1),
            depth: max(depth, 0),
            span: figure.span,
            content: .drawing(math, scale: scale)
        )
    }

    static func tableBox(
        table: TableBlock,
        geometry: TableLayout.Geometry,
        span: Bool
    ) -> LayoutBox {
        let width = geometry.colWidths.reduce(0, +)
        return LayoutBox(
            width: max(width, 1),
            height: max(geometry.contentHeight, 1),
            depth: 0,
            span: span,
            content: .table(geometry)
        )
    }

    static func captionHeight(caption: Caption, prefix: String, lineH: Double, columns: Int) -> Double {
        var height = 0.0
        if !caption.japanese.isEmpty || !prefix.isEmpty {
            height += lineH
        }
        if !caption.english.isEmpty {
            height += columns > 1 ? lineH : lineH * 0.9
        }
        return height
    }

    private static func resolvedWidth(
        spec: FigureWidthSpec,
        natural: Double?,
        columnWidth: Double,
        textWidth: Double,
        available: Double
    ) -> Double {
        switch spec {
        case .points(let w):
            return w
        case .columnWidth:
            return columnWidth
        case .textWidth:
            return textWidth
        case .unspecified:
            if let natural, natural > 0 {
                return min(natural, available)
            }
            return available
        }
    }
}
