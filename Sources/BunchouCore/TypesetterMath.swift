import Foundation

extension Typesetter {
    static func paintMath(_ box: MathBox, x: Double, y: Double, scale: Double = 1, into glyphs: inout [PlacedGlyph], rules: inout [PlacedRule], fills: inout [PlacedFill]) {
        func mapClip(_ clip: [[(x: Double, y: Double)]]) -> [[(x: Double, y: Double)]] {
            clip.map { poly in poly.map { (x: x + $0.x * scale, y: y + $0.y * scale) } }
        }
        for fill in box.fills where fill.points.count >= 3 {
            fills.append(PlacedFill(
                points: fill.points.map { (x: x + $0.x * scale, y: y + $0.y * scale) },
                paint: fill.paint,
                clip: mapClip(fill.clip)
            ))
        }
        for d in box.draws {
            let clip = mapClip(d.clip)
            switch d.kind {
            case .glyph(let text, let role, let size):
                // Why not one PlacedGlyph: PDFWriter paints only the first scalar of each glyph.
                var cx = x + d.x * scale
                let glyphSize = size * scale
                let measurer = FontLocator.defaultSet().flatMap { FontSetMeasurer(set: $0) }
                for scalar in text.unicodeScalars {
                    glyphs.append(PlacedGlyph(text: String(scalar), x: cx, y: y + d.y * scale, size: glyphSize, ruby: false, role: role, clip: clip))
                    if let measurer {
                        cx += measurer.advance(of: scalar, size: glyphSize, role: role)
                    } else {
                        cx += glyphSize * 0.5
                    }
                }
            case .rule(let width, let thickness):
                rules.append(PlacedRule(x1: x + d.x * scale, y: y + d.y * scale, x2: x + (d.x + width) * scale, y2: y + d.y * scale, thickness: thickness * scale, clip: clip))
            case .line(let x2, let y2, let thickness, let dashed):
                rules.append(PlacedRule(x1: x + d.x * scale, y: y + d.y * scale, x2: x + x2 * scale, y2: y + y2 * scale, thickness: thickness * scale, dashed: dashed, clip: clip))
            }
        }
    }

}
