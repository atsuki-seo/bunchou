import Foundation

/// Lays out blocks with the horizontal engine into a single fragment (reuse, no duplication).
enum EmbeddedHorizontalLayout {
    struct Fragment: Sendable {
        var width: Double
        var height: Double
        var glyphs: [PlacedGlyph]
        var rules: [PlacedRule]
        var fills: [PlacedFill]
        var images: [PlacedImage]
    }

    static func compose(
        blocks: [Block],
        measureWidth: Double,
        manuscript: Manuscript,
        fonts: FontSetMeasurer?,
        measurer: TextMeasuring,
        options: LayoutOptions,
        eqNo: inout Int
    ) throws -> Fragment {
        guard let bundle = try StyleRegistry.loadedCatalog().resolvedBundle(for: manuscript.setup.style) else {
            throw ParseError.message("unknown style: \(manuscript.setup.style)")
        }
        return try HorizontalStripPlacer.compose(
            blocks: blocks,
            measureWidth: measureWidth,
            manuscript: manuscript,
            bundle: bundle,
            fonts: fonts,
            measurer: measurer,
            options: options,
            eqNo: &eqNo
        )
    }

    static func bboxForExport(
        glyphs: [PlacedGlyph],
        rules: [PlacedRule],
        fills: [PlacedFill],
        images: [PlacedImage]
    ) -> (minX: Double, minY: Double, maxX: Double, maxY: Double, width: Double, height: Double) {
        bbox(glyphs: glyphs, rules: rules, fills: fills, images: images)
    }

    static func stamp(
        fragment: Fragment,
        xLeft: Double,
        yTop: Double,
        into glyphs: inout [PlacedGlyph],
        rules: inout [PlacedRule],
        fills: inout [PlacedFill],
        images: inout [PlacedImage]
    ) {
        let box = bbox(
            glyphs: fragment.glyphs,
            rules: fragment.rules,
            fills: fragment.fills,
            images: fragment.images
        )
        let dy = yTop - box.maxY
        let dx = xLeft - box.minX
        glyphs.append(contentsOf: fragment.glyphs.map { g in
            var c = g
            c.x += dx
            c.y += dy
            c.clip = g.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            return c
        })
        rules.append(contentsOf: fragment.rules.map { r in
            var copy = r
            copy.x1 += dx
            copy.x2 += dx
            copy.y += dy
            if let y2 = r.y2 { copy.y2 = y2 + dy }
            copy.clip = r.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            return copy
        })
        fills.append(contentsOf: fragment.fills.map { f in
            PlacedFill(
                points: f.points.map { (x: $0.x + dx, y: $0.y + dy) },
                paint: f.paint,
                clip: f.clip.map { poly in poly.map { (x: $0.x + dx, y: $0.y + dy) } }
            )
        })
        images.append(contentsOf: fragment.images.map { im in
            PlacedImage(path: im.path, x: im.x + dx, y: im.y + dy, width: im.width, height: im.height, pdf: im.pdf)
        })
    }

    private static func bbox(
        glyphs: [PlacedGlyph],
        rules: [PlacedRule],
        fills: [PlacedFill],
        images: [PlacedImage]
    ) -> (minX: Double, minY: Double, maxX: Double, maxY: Double, width: Double, height: Double) {
        var minX = Double.greatestFiniteMagnitude
        var minY = minX
        var maxX = -minX
        var maxY = -minX
        for g in glyphs {
            minX = min(minX, g.x)
            maxX = max(maxX, g.x + g.size)
            minY = min(minY, g.y)
            maxY = max(maxY, g.y + g.size)
        }
        for r in rules {
            minX = min(minX, min(r.x1, r.x2))
            maxX = max(maxX, max(r.x1, r.x2))
            minY = min(minY, r.y)
            maxY = max(maxY, r.y)
            if let y2 = r.y2 {
                minY = min(minY, y2)
                maxY = max(maxY, y2)
            }
        }
        for f in fills {
            for p in f.points {
                minX = min(minX, p.x)
                maxX = max(maxX, p.x)
                minY = min(minY, p.y)
                maxY = max(maxY, p.y)
            }
        }
        for im in images {
            minX = min(minX, im.x)
            maxX = max(maxX, im.x + im.width)
            minY = min(minY, im.y)
            maxY = max(maxY, im.y + im.height)
        }
        if minX == .greatestFiniteMagnitude {
            return (0, 0, 0, 0, 0, 0)
        }
        return (minX, minY, maxX, maxY, maxX - minX, maxY - minY)
    }
}