import Testing
@testable import BunchouCore
import Foundation

@Test func umlClassDiagramParsesCompartmentsAndRelations() throws {
    let doc = try UmlParse.parse("""
    class
    class Order {
      +id: String
      +place()
    }
    class Line
    Order "1" *-- "*" Line : contains
    """)
    #expect(doc.frontend == .uml)
    #expect(doc.kind == .classDiagram)
    #expect(doc.layoutFamily == .compoundGraph)
    let order = try #require(doc.nodes.first { $0.id == "Order" })
    #expect(order.compartments.count == 2)
    #expect(order.compartments[0].lines.contains("+id: String"))
    #expect(order.compartments[1].lines.contains("+place()"))
    #expect(doc.edges.contains { $0.from == "Order" && $0.to == "Line" && $0.relation == .composition })
}

@Test func umlFourteenKindsParseAndPaint() throws {
    let sources: [(DiagramKind, String, String)] = [
        (.classDiagram, "class\nclass Order\nclass Line\nOrder --> Line\n", "Order"),
        (.objectDiagram, "object\norder1 : Order\nline1 : Line\norder1 --> line1\n", "order1"),
        (.packageDiagram, "package\npackage Sales {\n  class Order\n}\n", "Sales"),
        (.componentDiagram, "component\n[OrderService]\n[Payment]\n[OrderService] --> [Payment]\n", "OrderService"),
        (.deploymentDiagram, "deployment\nnode AppServer\nnode Database\nAppServer -- Database\n", "AppServer"),
        (.profileDiagram, "profile\nstereotype Entity\nclass Order\nEntity --> Order\n", "Entity"),
        (.useCaseDiagram, "usecase\nactor Customer\nusecase (PlaceOrder)\nCustomer --> (PlaceOrder)\n", "Customer"),
        (.compositeStructure, "composite\nclass Car {\n  part Wheel\n  port Axle\n}\n", "Car"),
        (.communicationDiagram, "communication\nAlice -> Bob : 1: request\n", "Alice"),
        (.activityDiagram, "activity\nstart\naction Receive\nReceive --> Ship\nShip --> end\n", "Receive"),
        (.stateMachine, "state\n[*] --> Idle\nIdle --> Running : start\nRunning --> [*]\n", "Idle"),
        (.interactionOverview, "interaction\nref Login\nref Dashboard\nLogin --> Dashboard\n", "Login"),
        (.sequenceDiagram, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\nBob --> Alice : hi\n", "Alice"),
        (.timingDiagram, "timing\nsignal Clock\n  0: low\n  10: high\n  20: low\n", "Clock"),
    ]
    for (kind, source, needle) in sources {
        let doc = try UmlParse.parse(source)
        #expect(doc.kind == kind)
        let box = try DiagramPaint.mathBox(document: doc)
        #expect(box.width > 1)
        #expect(box.height > 1)
        let texts = box.draws.compactMap { draw -> String? in
            if case .glyph(let text, _, _) = draw.kind { return text }
            return nil
        }.joined()
        #expect(texts.contains(needle), "missing \(needle) in \(kind)")
        if kind == .sequenceDiagram {
            let aliceY = box.draws.compactMap { draw -> Double? in
                if case .glyph(let text, _, _) = draw.kind, text == "Alice" { return draw.y }
                return nil
            }.first
            let helloY = box.draws.compactMap { draw -> Double? in
                if case .glyph(let text, _, _) = draw.kind, text == "hello" { return draw.y }
                return nil
            }.first
            if let aliceY, let helloY {
                #expect(aliceY > helloY, "sequence heads should sit above messages")
            } else {
                Issue.record("missing Alice or hello glyphs")
            }
        }
    }
}

@Test func diagramKindMapsMermaidReadyFamilies() {
    #expect(DiagramKind.classDiagram.layoutFamily == .compoundGraph)
    #expect(DiagramKind.sequenceDiagram.layoutFamily == .sequence)
    #expect(DiagramKind.stateMachine.layoutFamily == .controlFlow)
    #expect(DiagramKind.flowchart.layoutFamily == .controlFlow)
    #expect(DiagramKind.parseHeader("classDiagram") == .classDiagram)
    #expect(DiagramKind.parseHeader("sequenceDiagram") == .sequenceDiagram)
    #expect(DiagramKind.parseHeader("stateDiagram") == .stateMachine)
    #expect(DiagramKind.parseHeader("flowchart") == .flowchart)
}

@Test func mermaidFrontendIsReservedOnSharedIR() {
    #expect(throws: ParseError.self) {
        try MermaidParse.parse("classDiagram\nclass Order")
    }
}

@Test func parseFigureUmlFieldKeepsDiagramBody() throws {
    let src = StyleTestSupport.manuscript(body: """
    ```bunchou-figure
    uml:
    class
    class Order
    caption: 注文のクラス
    ```
    """)
    let ms = try Parser.parse(src)
    guard case .figure(let fig)? = ms.blocks.first else {
        Issue.record("expected figure")
        return
    }
    #expect(fig.umlSource?.contains("class Order") == true)
    #expect(fig.pictureSource == nil)
    #expect(fig.diagramSource == nil)
}

@Test func umlFigurePaintsGlyphsOnThePage() throws {
    StyleTestSupport.useReferenceStylesheets()
    let src = StyleTestSupport.manuscript(body: """
    = 導入

    クラス図を図として置く。

    ```bunchou-figure
    uml:
    class
    class Order
    class Line
    Order --> Line
    caption: 注文と明細
    ```
    """)
    var ms = try Parser.parse(src)
    try StyleResolution.resolve(&ms, cliStyle: nil, configDefaultStyle: nil)
    guard let set = FontLocator.defaultSet(), let fonts = FontSetMeasurer(set: set) else {
        throw ParseError.message("fonts missing")
    }
    let layout = try Typesetter.layout(ms, fonts: fonts)
    let glyphs = layout.pages.flatMap(\.glyphs).filter { !$0.invisible }.map(\.text).joined()
    #expect(glyphs.contains("Order"))
    #expect(glyphs.contains("Line"))
    #expect(!layout.pages.flatMap(\.rules).isEmpty)
}

@Test func unknownUmlKindIsRejected() {
    #expect(throws: ParseError.self) {
        try UmlParse.parse("gantt\nTask A")
    }
}

@Test func stateMachineKeepsInitialAndFinalPseudostates() throws {
    let doc = try UmlParse.parse("state\n[*] --> Idle\nIdle --> Running : start\nRunning --> [*]\n")
    #expect(doc.edges.contains { $0.from == "[*]" && $0.to == "Idle" })
    #expect(doc.edges.contains { $0.from == "Running" && $0.to == "[*]" })
    let box = try DiagramPaint.mathBox(document: doc)
    #expect(box.draws.contains { draw in
        if case .line = draw.kind { return true }
        return false
    })
}

@Test func timingWaveformChangesLevel() throws {
    let box = try DiagramPaint.mathBox(uml: "timing\nsignal Clock\n  0: low\n  10: high\n  20: low\n")
    let ys = box.draws.compactMap { draw -> Double? in
        if case .line(_, let y2, _, _) = draw.kind { return y2 }
        if case .line = draw.kind { return draw.y }
        return nil
    }
    #expect((ys.max() ?? 0) - (ys.min() ?? 0) > 4)
    let lines = box.draws.compactMap { draw -> (Double, Double, Double, Double)? in
        if case .line(let x2, let y2, _, _) = draw.kind {
            return (draw.x, draw.y, x2, y2)
        }
        return nil
    }
    let verticals = lines.filter { abs($0.0 - $0.2) < 0.4 && abs($0.1 - $0.3) > 2 }
    #expect(!verticals.isEmpty)
}
