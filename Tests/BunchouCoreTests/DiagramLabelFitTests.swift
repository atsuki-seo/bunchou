import Foundation
import Testing
@testable import BunchouCore

private func glyphDraws(_ box: MathBox, _ needle: String) -> [(x: Double, y: Double, text: String)] {
    box.draws.compactMap { draw in
        guard case .glyph(let text, _, _) = draw.kind, text.contains(needle) else { return nil }
        return (draw.x, draw.y, text)
    }
}

private func lineDraws(_ box: MathBox) -> [(x1: Double, y1: Double, x2: Double, y2: Double)] {
    box.draws.compactMap { draw in
        guard case .line(let x2, let y2, _, _) = draw.kind else { return nil }
        return (draw.x, draw.y, x2, y2)
    }
}

private func hypot(_ a: Double, _ b: Double) -> Double { (a * a + b * b).squareRoot() }

private func distPointToSeg(px: Double, py: Double, x1: Double, y1: Double, x2: Double, y2: Double) -> Double {
    let vx = x2 - x1
    let vy = y2 - y1
    let L2 = vx * vx + vy * vy
    if L2 < 1e-9 { return hypot(px - x1, py - y1) }
    let t = max(0, min(1, ((px - x1) * vx + (py - y1) * vy) / L2))
    return hypot(px - (x1 + t * vx), py - (y1 + t * vy))
}

@Test func useCasePlaceOrderFitsEllipseOutline() throws {
    let doc = try UmlParse.parse("usecase\nusecase (PlaceOrder)\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let glyph = try #require(glyphDraws(box, "PlaceOrder").first)
    let outline = lineDraws(box)
    #expect(!outline.isEmpty)
    let xs = outline.flatMap { [$0.x1, $0.x2] }
    let ys = outline.flatMap { [$0.y1, $0.y2] }
    let minX = try #require(xs.min())
    let maxX = try #require(xs.max())
    let minY = try #require(ys.min())
    let maxY = try #require(ys.max())
    #expect(glyph.x > minX + 2)
    #expect(glyph.x < maxX - 2)
    #expect(glyph.y > minY + 2)
    #expect(glyph.y < maxY - 2)
    let cx = (minX + maxX) / 2
    let cy = (minY + maxY) / 2
    let rx = max((maxX - minX) / 2, 0.1)
    let ry = max((maxY - minY) / 2, 0.1)
    let v = ((glyph.x - cx) / rx) * ((glyph.x - cx) / rx) + ((glyph.y - cy) / ry) * ((glyph.y - cy) / ry)
    #expect(v < 0.85)
}

@Test func decisionValidQuestionFitsDiamond() throws {
    let doc = try UmlParse.parse("activity\ndecision Valid?\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let glyph = try #require(glyphDraws(box, "Valid?").first)
    let outline = lineDraws(box)
    let xs = outline.flatMap { [$0.x1, $0.x2] }
    let ys = outline.flatMap { [$0.y1, $0.y2] }
    let minX = try #require(xs.min())
    let maxX = try #require(xs.max())
    let minY = try #require(ys.min())
    let maxY = try #require(ys.max())
    let cx = (minX + maxX) / 2
    let cy = (minY + maxY) / 2
    let hw = max((maxX - minX) / 2, 0.1)
    let hh = max((maxY - minY) / 2, 0.1)
    let v = abs(glyph.x - cx) / hw + abs(glyph.y - cy) / hh
    #expect(v < 0.85)
}

@Test func classCompartmentLinesStayInsideBox() throws {
    let doc = try UmlParse.parse("""
    class
    class Order {
      +id: String
      +place()
    }
    """)
    let box = try DiagramPaint.mathBox(document: doc)
    let outline = lineDraws(box).filter { abs($0.x2 - $0.x1) > 8 || abs($0.y2 - $0.y1) > 8 }
    let xs = outline.flatMap { [$0.x1, $0.x2] }
    let minX = try #require(xs.min())
    let maxX = try #require(xs.max())
    for needle in ["String", "+place()"] {
        let glyph = try #require(glyphDraws(box, needle).first)
        #expect(glyph.x > minX + 1)
        #expect(glyph.x < maxX - 1)
    }
}

@Test func associationMultiplicitySitsOffStroke() throws {
    let doc = try UmlParse.parse("class\nclass A\nclass B\nA \"1\" --> \"*\" B\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let lines = lineDraws(box)
    guard let assoc = lines.first(where: { hypot($0.x2 - $0.x1, $0.y2 - $0.y1) > 20 }) else {
        Issue.record("association line missing")
        return
    }
    let one = try #require(glyphDraws(box, "1").first)
    let d = distPointToSeg(px: one.x, py: one.y, x1: assoc.x1, y1: assoc.y1, x2: assoc.x2, y2: assoc.y2)
    #expect(d > 2.0)
}

@Test func graphQuotesLabelBesideEdge() throws {
    let source = #"""
\begin{tikzpicture}
\graph [nodes={draw}] { a ->["hi"] b };
\end{tikzpicture}
"""#
    let picture = try PictureParse.parsePictureSource(source)
    let program = PictureLower.lower(picture)
    let box = PicturePaint.mathBox(from: program)
    let hi = try #require(glyphDraws(box, "hi").first)
    let edges = program.commands.compactMap { cmd -> (PointCM, PointCM)? in
        guard case .strokePolyline(let pts, _, _) = cmd, pts.count == 2 else { return nil }
        return (pts[0], pts[1])
    }
    let edge = try #require(edges.first)
    let mx = (edge.0.x + edge.1.x) / 2 * (72.0 / 2.54)
    let my = (edge.0.y + edge.1.y) / 2 * (72.0 / 2.54)
    #expect(hypot(hi.x - mx, hi.y - my) > 2.5)
}

@Test func communicationMessageLabelClearsStrokeAndBoxes() throws {
    let doc = try UmlParse.parse("communication\nAlice -> Bob : 1: request\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let request = try #require(glyphDraws(box, "request").first)
    let seq = try #require(glyphDraws(box, "1:").first)
    let lines = lineDraws(box)
    guard let message = lines.max(by: { hypot($0.x2 - $0.x1, $0.y2 - $0.y1) < hypot($1.x2 - $1.x1, $1.y2 - $1.y1) }) else {
        Issue.record("communication message line missing")
        return
    }
    let requestDist = distPointToSeg(px: request.x, py: request.y, x1: message.x1, y1: message.y1, x2: message.x2, y2: message.y2)
    let seqDist = distPointToSeg(px: seq.x, py: seq.y, x1: message.x1, y1: message.y1, x2: message.x2, y2: message.y2)
    #expect(requestDist > 2.5)
    #expect(seqDist > 2.5)
    let alice = try #require(glyphDraws(box, "Alice").first)
    let bob = try #require(glyphDraws(box, "Bob").first)
    #expect(seq.x > alice.x + 4)
    #expect(request.x < bob.x - 4)
}

@Test func sequenceReturnLabelSitsAboveTheLine() throws {
    let doc = try UmlParse.parse("""
    sequence
    participant Alice
    participant Bob
    Bob --> Alice : hi
    """)
    let box = try DiagramPaint.mathBox(document: doc)
    let hi = try #require(glyphDraws(box, "hi").first)
    let lines = lineDraws(box).filter { abs($0.y2 - $0.y1) < 1.0 && hypot($0.x2 - $0.x1, $0.y2 - $0.y1) > 20 }
    guard var message = lines.first else {
        Issue.record("sequence message line missing")
        return
    }
    for line in lines.dropFirst() {
        if hypot(line.x2 - line.x1, line.y2 - line.y1) > hypot(message.x2 - message.x1, message.y2 - message.y1) {
            message = line
        }
    }
    #expect(!lines.isEmpty)
    #expect(hi.y > message.y1 + 2.0)
}

@Test func providedInterfaceNameClearsCircle() throws {
    let doc = try UmlParse.parse("component\n[OrderService]\nprovided OrderService IOrder\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let name = try #require(glyphDraws(box, "IOrder").first)
    let outline = lineDraws(box)
    let nearest = outline.map { distPointToSeg(px: name.x, py: name.y, x1: $0.x1, y1: $0.y1, x2: $0.x2, y2: $0.y2) }.min() ?? 0
    #expect(nearest > 2.0)
}

@Test func packageTabNameClearsTabStroke() throws {
    let doc = try UmlParse.parse("package\npackage Sales {\n  class Order\n}\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let sales = try #require(glyphDraws(box, "Sales").first)
    let outline = lineDraws(box)
    let nearest = outline.map { distPointToSeg(px: sales.x, py: sales.y, x1: $0.x1, y1: $0.y1, x2: $0.x2, y2: $0.y2) }.min() ?? 0
    #expect(nearest > 2.0)
}

@Test func actorNameSitsBelowStickFigureWithClearance() throws {
    let doc = try UmlParse.parse("usecase\nactor Customer\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let name = try #require(glyphDraws(box, "Customer").first)
    let legs = lineDraws(box).filter { abs($0.x2 - $0.x1) > 2 && abs($0.y2 - $0.y1) > 2 }
    let feetY = try #require(legs.flatMap { [$0.y1, $0.y2] }.min())
    #expect(name.y < feetY - 2.0)
}

@Test func actorAssociationClearsNameBelow() throws {
    let doc = try UmlParse.parse("usecase\nactor Customer\nusecase (PlaceOrder)\nCustomer --> (PlaceOrder)\n")
    let box = try DiagramPaint.mathBox(document: doc)
    let name = try #require(glyphDraws(box, "Customer").first)
    let assoc = try #require(lineDraws(box).first { hypot($0.x2 - $0.x1, $0.y2 - $0.y1) > 20 })
    let d = distPointToSeg(px: name.x, py: name.y, x1: assoc.x1, y1: assoc.y1, x2: assoc.x2, y2: assoc.y2)
    #expect(d > 2.5)
    #expect(name.y < min(assoc.y1, assoc.y2) - 1.0)
}

@Test func longerNodeNameWidensPaintedBox() throws {
    let short = try PictureParse.parsePictureSource(#"\node[draw] {A};"#)
    let long = try PictureParse.parsePictureSource(#"\node[draw] {OrderServiceImpl};"#)
    let shortBox = PictureLower.lower(short).bbox
    let longBox = PictureLower.lower(long).bbox
    #expect(longBox.width > shortBox.width + 0.4)
}
