enum TableLayout {
    struct Entry: Sendable {
        var cell: TableCell
        var col: Int
        var span: Int
        var wrapW: Double
        var breaks: [LineBreak]
        var items: [BoxItem]
    }

    struct RowPlan: Sendable {
        var height: Double
        var entries: [Entry]
    }

    struct Geometry: Sendable {
        var colCount: Int
        var specs: [TableColumnSpec]
        var colWidths: [Double]
        var rowPlans: [RowPlan]
        var cellSize: Double
        var pad: Double

        var contentHeight: Double {
            rowPlans.reduce(0) { $0 + $1.height }
        }
    }

    static func columnCount(of rows: [[TableCell]]) -> Int {
        var width = 0
        for row in rows {
            var col = 0
            for cell in row {
                col += cell.colspan
            }
            width = max(width, col)
        }
        return max(width, 1)
    }

    static func resolveSpecs(_ table: TableBlock, colCount: Int) -> [TableColumnSpec] {
        var specs = table.columnSpecs ?? []
        if specs.isEmpty {
            specs = Array(repeating: TableColumnSpec(align: .left, width: .auto), count: colCount)
        }
        while specs.count < colCount {
            specs.append(TableColumnSpec(align: .left, width: .auto))
        }
        if specs.count > colCount { specs = Array(specs.prefix(colCount)) }
        return specs
    }

    static func columnWidths(specs: [TableColumnSpec], totalWidth: Double) -> [Double] {
        var fixed = 0.0
        var auto = 0
        for s in specs {
            if case .fixedPt(let w) = s.width { fixed += w } else { auto += 1 }
        }
        let autoW = auto > 0 ? max(0, totalWidth - fixed) / Double(auto) : 0
        return specs.map { s in
            if case .fixedPt(let w) = s.width { return w }
            return autoW
        }
    }

    static func solveBreaks(items: [BoxItem], wrapW: Double) -> [LineBreak] {
        let solved = Breaker.solve(items, lineWidth: wrapW)
        if let breaks = solved?.breaks, !breaks.isEmpty { return breaks }
        return [LineBreak(start: 0, end: max(items.count - 1, 0), ratio: 0, demerits: 0)]
    }

    static func prepareGeometry(
        table: TableBlock,
        width: Double,
        lineH: Double,
        fontSize: Double,
        padEm: Double,
        measurer: TextMeasuring,
        fonts: FontSetMeasurer?,
        constants: MathConstants
    ) -> Geometry {
        let colCount = columnCount(of: table.rows)
        let specs = resolveSpecs(table, colCount: colCount)
        let colWidths = columnWidths(specs: specs, totalWidth: width)
        let cellSize = fontSize * 0.95
        let pad = cellSize * padEm
        var carry: [Int] = Array(repeating: 0, count: colCount)
        var rowPlans: [RowPlan] = []
        for row in table.rows {
            var occupied = [Bool](repeating: false, count: colCount)
            for i in 0..<colCount {
                occupied[i] = carry[i] > 0
                if carry[i] > 0 { carry[i] -= 1 }
            }
            var col = 0
            var cellIndex = 0
            var entries: [Entry] = []
            var rowH = lineH + pad * 2
            while cellIndex < row.count {
                while col < colCount, occupied[col] { col += 1 }
                if col >= colCount { break }
                let cell = row[cellIndex]
                cellIndex += 1
                let span = min(cell.colspan, colCount - col)
                var cellW = 0.0
                for j in col..<(col + span) { cellW += colWidths[j] }
                let wrapW = max(1, cellW - pad * 2)
                let items = Typesetter.buildItems(cell.inlines, size: cellSize, measurer: measurer, fonts: fonts, constants: constants, indent: false)
                let breaks = solveBreaks(items: items, wrapW: wrapW)
                rowH = max(rowH, Double(breaks.count) * lineH + pad * 2)
                entries.append(Entry(cell: cell, col: col, span: span, wrapW: wrapW, breaks: breaks, items: items))
                if cell.rowspan > 1 {
                    for j in col..<(col + span) {
                        carry[j] = max(carry[j], cell.rowspan - 1)
                    }
                }
                col += span
            }
            rowPlans.append(RowPlan(height: rowH, entries: entries))
        }
        return Geometry(colCount: colCount, specs: specs, colWidths: colWidths, rowPlans: rowPlans, cellSize: cellSize, pad: pad)
    }

    static func height(of geometry: Geometry, rows rowRange: Range<Int>) -> Double {
        guard !rowRange.isEmpty else { return 0 }
        return rowRange.reduce(0.0) { $0 + geometry.rowPlans[$1].height }
    }

    static func place(
        table: TableBlock,
        geometry: Geometry,
        x: Double,
        yTop: inout Double,
        lineH: Double,
        measurer: TextMeasuring,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill],
        rows rowRange: Range<Int>? = nil,
        repeatHeaderFrom geometryForHeader: Geometry? = nil,
        headerRows: Int = 0
    ) {
        let geo = geometry
        var colX: [Double] = [x]
        for w in geo.colWidths { colX.append(colX.last! + w) }
        let tableTop = yTop
        var rowBottoms: [Double] = []
        let range = rowRange ?? 0..<geo.rowPlans.count
        let headerGeo = geometryForHeader ?? geo
        let hRows = min(headerRows, headerGeo.rowPlans.count)
        if let start = rowRange?.lowerBound, start > 0, hRows > 0 {
            for plan in headerGeo.rowPlans.prefix(hRows) {
                placeRowPlan(plan, geo: geo, colX: colX, yTop: &yTop, rowBottoms: &rowBottoms, lineH: lineH, measurer: measurer, glyphs: &glyphs, rules: &rules, fills: &fills)
            }
        }
        for idx in range {
            let plan = geo.rowPlans[idx]
            placeRowPlan(plan, geo: geo, colX: colX, yTop: &yTop, rowBottoms: &rowBottoms, lineH: lineH, measurer: measurer, glyphs: &glyphs, rules: &rules, fills: &fills)
        }
        drawRules(style: table.rules, colX: colX, rowBottoms: rowBottoms, tableTop: tableTop, tableBottom: yTop, rules: &rules)
    }

    static func placeRowPlan(
        _ plan: RowPlan,
        geo: Geometry,
        colX: [Double],
        yTop: inout Double,
        rowBottoms: inout [Double],
        lineH: Double,
        measurer: TextMeasuring,
        glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill]
    ) {
        let rowTop = yTop
        yTop -= plan.height
        rowBottoms.append(yTop)
        for entry in plan.entries {
            let align = entry.cell.align ?? geo.specs[entry.col].align
            var ly = rowTop - geo.pad - geo.cellSize
            for br in entry.breaks {
                let natural = lineNatural(items: entry.items, br: br)
                let lx = alignedX(base: colX[entry.col] + geo.pad, natural: natural, width: entry.wrapW, align: align)
                Typesetter.placeLine(entry.items, br, x: lx, y: ly, width: entry.wrapW, size: geo.cellSize, measurer: measurer, into: &glyphs, rules: &rules, fills: &fills)
                ly -= lineH
            }
        }
    }

    static func lineNatural(items: [BoxItem], br: LineBreak) -> Double {
        guard br.start <= br.end, br.start < items.count else { return 0 }
        let end = min(br.end, items.count - 1)
        var n = 0.0
        for i in br.start...end { n += items[i].width }
        return n
    }

    static func alignedX(base: Double, natural: Double, width: Double, align: TableHAlign) -> Double {
        switch align {
        case .left: return base
        case .center: return base + max(0, (width - natural) / 2)
        case .right: return base + max(0, width - natural)
        }
    }

    static func drawRules(style: TableRulesStyle, colX: [Double], rowBottoms: [Double], tableTop: Double, tableBottom: Double, rules: inout [PlacedRule]) {
        func hline(_ y: Double) {
            rules.append(PlacedRule(x1: colX[0], y: y, x2: colX[colX.count - 1]))
        }
        switch style {
        case .none:
            break
        case .rows:
            for y in rowBottoms { hline(y) }
        case .all:
            hline(tableTop)
            for y in rowBottoms { hline(y) }
            for x in colX {
                rules.append(PlacedRule(x1: x, y: tableTop, x2: x, y2: tableBottom))
            }
        case .frame:
            hline(tableTop)
            if let last = rowBottoms.last { hline(last) }
            rules.append(PlacedRule(x1: colX[0], y: tableTop, x2: colX[0], y2: tableBottom))
            rules.append(PlacedRule(x1: colX[colX.count - 1], y: tableTop, x2: colX[colX.count - 1], y2: tableBottom))
        }
    }
}