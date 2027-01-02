import Foundation

public enum UmlParse {
    public static func parse(_ source: String) throws -> DiagramDocument {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var index = 0
        skipNoise(lines, index: &index)
        guard index < lines.count else {
            throw ParseError.message("uml figure needs a diagram kind")
        }
        let header = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
        guard let kind = DiagramKind.parseHeader(header), kind != .flowchart else {
            throw ParseError.message("unknown UML diagram kind: \(header)")
        }
        index += 1
        var doc = DiagramDocument(frontend: .uml, kind: kind)
        switch kind.layoutFamily {
        case .sequence:
            try parseSequence(lines, index: &index, into: &doc)
        case .timing:
            try parseTiming(lines, index: &index, into: &doc)
        case .controlFlow:
            try parseControlFlow(lines, index: &index, parentId: nil, stopAtBrace: false, into: &doc)
        case .compoundGraph:
            try parseCompound(lines, index: &index, parentId: nil, stopAtBrace: false, into: &doc)
        }
        if doc.nodes.isEmpty && doc.participants.isEmpty && doc.signals.isEmpty && doc.messages.isEmpty {
            throw ParseError.message("uml figure has no elements")
        }
        return doc
    }

    private static func parseCompound(
        _ lines: [String],
        index: inout Int,
        parentId: String?,
        stopAtBrace: Bool,
        into doc: inout DiagramDocument
    ) throws {
        while index < lines.count {
            let raw = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            if raw.isEmpty {
                index += 1
                continue
            }
            if raw == "}" {
                if stopAtBrace {
                    index += 1
                    return
                }
                index += 1
                continue
            }
            if raw.hasSuffix("{") {
                index += 1
                let head = String(raw.dropLast()).trimmingCharacters(in: .whitespaces)
                let node = try declareNode(head, kind: doc.kind, parentId: parentId)
                upsert(node, into: &doc)
                try readBlock(lines, index: &index, nodeId: node.id, into: &doc)
                continue
            }
            index += 1
            if let iface = parseInterfaceAdornment(raw) {
                upsert(iface.node, into: &doc)
                doc.edges.append(iface.edge)
                continue
            }
            if let edge = parseEdge(raw) {
                ensureEndpoint(edge.from, kind: doc.kind, parentId: parentId, into: &doc)
                ensureEndpoint(edge.to, kind: doc.kind, parentId: parentId, into: &doc)
                doc.edges.append(classifyEdge(edge))
                continue
            }
            let node = try declareNode(raw, kind: doc.kind, parentId: parentId)
            upsert(node, into: &doc)
        }
        if stopAtBrace {
            throw ParseError.message("unclosed uml {")
        }
    }

    private static func readBlock(
        _ lines: [String],
        index: inout Int,
        nodeId: String,
        into doc: inout DiagramDocument
    ) throws {
        var attributes: [String] = []
        var operations: [String] = []
        let bodyStart = index
        var sawChild = false
        while index < lines.count {
            let raw = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            if raw == "}" || raw.isEmpty {
                if raw == "}" { break }
                index += 1
                continue
            }
            if raw.hasSuffix("{") || parseEdge(raw) != nil || looksLikeDeclaration(raw, kind: doc.kind) {
                sawChild = true
                break
            }
            index += 1
            if raw.contains("(") {
                operations.append(raw)
            } else {
                attributes.append(raw)
            }
        }
        if sawChild {
            index = bodyStart
            try parseCompound(lines, index: &index, parentId: nodeId, stopAtBrace: true, into: &doc)
            return
        }
        if index < lines.count, stripComment(lines[index]).trimmingCharacters(in: .whitespaces) == "}" {
            index += 1
        } else {
            throw ParseError.message("unclosed uml {")
        }
        if let i = doc.nodes.firstIndex(where: { $0.id == nodeId }) {
            var compartments: [DiagramCompartment] = []
            if !attributes.isEmpty { compartments.append(DiagramCompartment(lines: attributes)) }
            if !operations.isEmpty { compartments.append(DiagramCompartment(lines: operations)) }
            doc.nodes[i].compartments = compartments
        }
    }

    private static func parseControlFlow(
        _ lines: [String],
        index: inout Int,
        parentId: String?,
        stopAtBrace: Bool,
        into doc: inout DiagramDocument
    ) throws {
        while index < lines.count {
            let raw = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            if raw.isEmpty {
                index += 1
                continue
            }
            if raw == "}" {
                index += 1
                if stopAtBrace { return }
                continue
            }
            if raw.hasSuffix("{") {
                index += 1
                let head = String(raw.dropLast()).trimmingCharacters(in: .whitespaces)
                let node = controlNode(head, kind: doc.kind, parentId: parentId)
                upsert(node, into: &doc)
                try parseControlFlow(lines, index: &index, parentId: node.id, stopAtBrace: true, into: &doc)
                continue
            }
            index += 1
            if let edge = parseEdge(raw) {
                ensureControlEndpoint(edge.from, kind: doc.kind, into: &doc)
                ensureControlEndpoint(edge.to, kind: doc.kind, into: &doc)
                doc.edges.append(edge)
                continue
            }
            upsert(controlNode(raw, kind: doc.kind, parentId: parentId), into: &doc)
        }
        if stopAtBrace {
            throw ParseError.message("unclosed uml {")
        }
    }

    private static func parseSequence(_ lines: [String], index: inout Int, into doc: inout DiagramDocument) throws {
        var fragmentStack: [(kind: String, label: String, start: Int)] = []
        while index < lines.count {
            let raw = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            index += 1
            if raw.isEmpty { continue }
            let lower = raw.lowercased()
            if lower.hasPrefix("participant ") || lower.hasPrefix("actor ") {
                let name = String(raw.split(separator: " ", maxSplits: 1).last ?? "")
                    .trimmingCharacters(in: .whitespaces)
                addParticipant(name, into: &doc)
                continue
            }
            if lower == "end" {
                if let open = fragmentStack.popLast() {
                    doc.fragments.append(DiagramFragment(
                        kind: open.kind,
                        label: open.label,
                        startIndex: open.start,
                        endIndex: max(doc.messages.count - 1, open.start)
                    ))
                }
                continue
            }
            if lower.hasPrefix("alt ") || lower.hasPrefix("opt ") || lower.hasPrefix("loop ") || lower.hasPrefix("par ")
                || lower == "else" || lower.hasPrefix("else ") {
                if lower == "else" || lower.hasPrefix("else ") {
                    if let open = fragmentStack.popLast() {
                        doc.fragments.append(DiagramFragment(
                            kind: open.kind,
                            label: open.label,
                            startIndex: open.start,
                            endIndex: max(doc.messages.count - 1, open.start)
                        ))
                    }
                }
                let parts = raw.split(separator: " ", maxSplits: 1).map(String.init)
                fragmentStack.append((
                    kind: parts[0].lowercased(),
                    label: parts.count > 1 ? parts[1] : parts[0],
                    start: doc.messages.count
                ))
                continue
            }
            if lower.hasPrefix("activate ") {
                let name = ident(String(raw.dropFirst(9)))
                addParticipant(name, into: &doc)
                doc.activations.append(DiagramActivation(participant: name, startIndex: doc.messages.count, endIndex: doc.messages.count))
                continue
            }
            if lower.hasPrefix("deactivate ") {
                let name = ident(String(raw.dropFirst(11)))
                if let i = doc.activations.lastIndex(where: { $0.participant == name }) {
                    doc.activations[i].endIndex = max(doc.messages.count - 1, doc.activations[i].startIndex)
                }
                continue
            }
            if lower.hasPrefix("note ") {
                continue
            }
            if let message = parseMessage(raw) {
                addParticipant(message.from, into: &doc)
                addParticipant(message.to, into: &doc)
                doc.messages.append(message)
                continue
            }
            throw ParseError.message("cannot parse sequence line: \(raw)")
        }
        while let open = fragmentStack.popLast() {
            doc.fragments.append(DiagramFragment(
                kind: open.kind,
                label: open.label,
                startIndex: open.start,
                endIndex: max(doc.messages.count - 1, open.start)
            ))
        }
        for name in doc.participants {
            upsert(DiagramNode(id: name, label: name, shape: .rectangle), into: &doc)
        }
    }

    private static func parseTiming(_ lines: [String], index: inout Int, into doc: inout DiagramDocument) throws {
        var current: DiagramSignal?
        var autoTime = 0.0
        func flush() {
            if let current { doc.signals.append(current) }
        }
        while index < lines.count {
            let raw = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            index += 1
            if raw.isEmpty { continue }
            if raw.lowercased().hasPrefix("signal ") {
                flush()
                let name = String(raw.dropFirst(7)).trimmingCharacters(in: .whitespaces)
                current = DiagramSignal(name: name)
                autoTime = 0
                continue
            }
            if let message = parseMessage(raw) {
                addParticipant(message.from, into: &doc)
                addParticipant(message.to, into: &doc)
                doc.messages.append(message)
                continue
            }
            guard current != nil else {
                throw ParseError.message("timing writes events under a signal")
            }
            if let colon = raw.firstIndex(of: ":") {
                let timeText = String(raw[..<colon]).trimmingCharacters(in: .whitespaces)
                let value = String(raw[raw.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                let time = Double(timeText) ?? autoTime
                current?.events.append(DiagramSignalEvent(time: time, value: value))
                autoTime = time + 1
            } else {
                current?.events.append(DiagramSignalEvent(time: autoTime, value: raw))
                autoTime += 1
            }
        }
        flush()
        for signal in doc.signals {
            upsert(DiagramNode(id: signal.name, label: signal.name, shape: .rectangle), into: &doc)
        }
    }

    private static func declareNode(_ raw: String, kind: DiagramKind, parentId: String?) throws -> DiagramNode {
        var text = raw
        var stereotype: String?
        var isAbstract = false
        if let extracted = extractStereotype(&text) {
            stereotype = extracted
        }
        if text.lowercased().hasPrefix("abstract ") {
            isAbstract = true
            text = String(text.dropFirst(9)).trimmingCharacters(in: .whitespaces)
        }
        let tokens = text.split(separator: " ", maxSplits: 1).map { String($0) }
        let head = tokens.first?.lowercased() ?? ""
        let rest = tokens.count > 1 ? tokens[1].trimmingCharacters(in: .whitespaces) : text

        switch kind {
        case .useCaseDiagram:
            if head == "actor" {
                return DiagramNode(id: ident(rest), label: ident(rest), stereotype: stereotype, shape: .actor, parentId: parentId)
            }
            if head == "subject" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: stereotype, shape: .frame, parentId: parentId)
            }
            if head == "usecase" {
                let name = unwrap(rest, open: "(", close: ")")
                return DiagramNode(id: ident(name), label: name, stereotype: stereotype, shape: .ellipse, parentId: parentId)
            }
            if text.hasPrefix("(") {
                let name = unwrap(text, open: "(", close: ")")
                return DiagramNode(id: ident(name), label: name, stereotype: stereotype, shape: .ellipse, parentId: parentId)
            }
            return DiagramNode(id: ident(text), label: text, stereotype: stereotype, shape: .ellipse, parentId: parentId)
        case .componentDiagram:
            let name = unwrap(head == "component" ? rest : text, open: "[", close: "]")
            return DiagramNode(id: ident(name), label: name, stereotype: stereotype ?? "component", shape: .component, parentId: parentId)
        case .deploymentDiagram:
            if head == "node" || head == "device" {
                let name = rest.hasPrefix(":") ? String(rest.dropFirst()) : rest
                let labeled = rest.hasPrefix(":") ? rest : ":\(rest)"
                return DiagramNode(id: ident(name), label: labeled, stereotype: stereotype, shape: .node3d, parentId: parentId)
            }
            if head == "artifact" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: "artifact", shape: .rectangle, parentId: parentId)
            }
            let name = text.hasPrefix(":") ? String(text.dropFirst()) : text
            let labeled = text.hasPrefix(":") ? text : ":\(text)"
            return DiagramNode(id: ident(name), label: labeled, stereotype: stereotype, shape: .node3d, parentId: parentId)
        case .packageDiagram:
            if head == "class" || head == "interface" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: stereotype, shape: .rectangle, parentId: parentId)
            }
            let name = head == "package" ? rest : text
            return DiagramNode(id: ident(name), label: name, stereotype: stereotype, shape: .package, parentId: parentId)
        case .objectDiagram:
            if head == "object" {
                return objectNode(rest, stereotype: stereotype, parentId: parentId)
            }
            return objectNode(text, stereotype: stereotype, parentId: parentId)
        case .profileDiagram:
            if head == "class" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: stereotype, shape: .rectangle, parentId: parentId)
            }
            if head == "profile" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: stereotype ?? "profile", shape: .package, parentId: parentId)
            }
            let name = head == "stereotype" ? rest : text
            return DiagramNode(id: ident(name), label: name, stereotype: stereotype ?? "stereotype", shape: .rectangle, parentId: parentId)
        case .compositeStructure:
            if head == "part" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: head, shape: .rectangle, parentId: parentId)
            }
            if head == "port" {
                return DiagramNode(id: ident(rest), label: rest, stereotype: head, shape: .port, parentId: parentId)
            }
            let name = head == "class" ? rest : text
            return DiagramNode(id: ident(name), label: name, stereotype: stereotype, shape: .rectangle, parentId: parentId)
        default:
            if head == "class" || head == "interface" || head == "enum" {
                return DiagramNode(
                    id: ident(rest),
                    label: rest,
                    stereotype: stereotype ?? (head == "class" ? nil : head),
                    shape: .rectangle,
                    parentId: parentId,
                    isAbstract: isAbstract
                )
            }
            if head == "actor" {
                return DiagramNode(id: ident(rest), label: ident(rest), stereotype: stereotype, shape: .actor, parentId: parentId)
            }
            return DiagramNode(id: ident(text), label: text, stereotype: stereotype, shape: .rectangle, parentId: parentId)
        }
    }

    private static func objectNode(_ raw: String, stereotype: String?, parentId: String?) -> DiagramNode {
        if let colon = raw.firstIndex(of: ":") {
            let name = String(raw[..<colon]).trimmingCharacters(in: .whitespaces)
            let type = String(raw[raw.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            let label = name.isEmpty ? type : "\(name) : \(type)"
            return DiagramNode(
                id: ident(name.isEmpty ? type : name),
                label: label,
                stereotype: stereotype,
                shape: .rectangle,
                parentId: parentId,
                underline: true
            )
        }
        return DiagramNode(id: ident(raw), label: raw, stereotype: stereotype, shape: .rectangle, parentId: parentId)
    }

    private static func controlNode(_ raw: String, kind: DiagramKind, parentId: String?) -> DiagramNode {
        let lower = raw.lowercased()
        if raw == "[*]" || lower == "start" || lower == "initial" {
            return DiagramNode(id: lower == "start" || lower == "initial" ? lower : "[*]", label: "", shape: .initial, parentId: parentId)
        }
        if lower == "end" || lower == "stop" || lower == "final" {
            return DiagramNode(id: lower, label: "", shape: .finalState, parentId: parentId)
        }
        if lower == "fork" || lower == "join" {
            return DiagramNode(id: lower, label: "", shape: .bar, parentId: parentId)
        }
        if lower.hasPrefix("decision ") {
            let name = String(raw.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            return DiagramNode(id: ident(name), label: name, shape: .diamond, parentId: parentId)
        }
        if lower.hasPrefix("action ") {
            let name = String(raw.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            return DiagramNode(id: ident(name), label: name, shape: .rounded, parentId: parentId)
        }
        if lower.hasPrefix("state ") {
            let name = String(raw.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            return DiagramNode(id: ident(name), label: name, shape: .rounded, parentId: parentId)
        }
        if lower.hasPrefix("ref ") || lower.hasPrefix("sd ") {
            let name = String(raw.split(separator: " ", maxSplits: 1).last ?? "")
            return DiagramNode(id: ident(name), label: raw, shape: .frame, parentId: parentId)
        }
        if raw.hasSuffix("?") {
            return DiagramNode(id: ident(raw), label: raw, shape: .diamond, parentId: parentId)
        }
        if kind == .activityDiagram || kind == .stateMachine {
            return DiagramNode(id: ident(raw), label: raw, shape: .rounded, parentId: parentId)
        }
        return DiagramNode(id: ident(raw), label: raw, shape: .rectangle, parentId: parentId)
    }

    private static func parseInterfaceAdornment(_ raw: String) -> (node: DiagramNode, edge: DiagramEdge)? {
        let lower = raw.lowercased()
        let provided = lower.hasPrefix("provided ")
        let required = lower.hasPrefix("required ")
        guard provided || required else { return nil }
        let rest = String(raw.dropFirst(provided ? 9 : 9)).trimmingCharacters(in: .whitespaces)
        let parts = rest.split(separator: " ", maxSplits: 1).map { String($0) }
        guard parts.count == 2 else { return nil }
        let owner = ident(parts[0])
        let name = ident(parts[1])
        let shape: DiagramNodeShape = provided ? .provided : .required
        return (
            DiagramNode(id: name, label: name, shape: shape, parentId: owner),
            DiagramEdge(from: owner, to: name, relation: .association)
        )
    }

    private static func classifyEdge(_ edge: DiagramEdge) -> DiagramEdge {
        var next = edge
        let label = (edge.label ?? "").lowercased()
        if label.contains("include") { next.relation = .include; next.dashed = true }
        if label.contains("extend") { next.relation = .extend; next.dashed = true }
        if label.contains("merge") { next.dashed = true }
        if label.contains("deploy") { next.relation = .dependency; next.dashed = true }
        if label.contains("extension") { next.relation = .generalization }
        return next
    }

    private static func parseEdge(_ raw: String) -> DiagramEdge? {
        let ops: [(String, DiagramRelation, Bool, Bool)] = [
            ("<|--", .generalization, false, true),
            ("--|>", .generalization, false, false),
            ("<|..", .realization, true, true),
            ("..|>", .realization, true, false),
            ("*--", .composition, false, false),
            ("--*", .composition, false, true),
            ("o--", .aggregation, false, false),
            ("--o", .aggregation, false, true),
            ("..>", .dependency, true, false),
            ("<..", .dependency, true, true),
            ("-->", .directed, false, false),
            ("<--", .directed, false, true),
            ("->>", .message, false, false),
            ("-->>", .returnMessage, true, false),
            ("->", .message, false, false),
            ("--", .association, false, false),
        ]
        var found: (range: Range<String.Index>, relation: DiagramRelation, dashed: Bool, flip: Bool, token: String)?
        for (token, relation, dashed, flip) in ops {
            if let range = raw.range(of: token) {
                if found == nil
                    || range.lowerBound < found!.range.lowerBound
                    || (range.lowerBound == found!.range.lowerBound && token.count > found!.token.count) {
                    found = (range, relation, dashed, flip, token)
                }
            }
        }
        guard let found else { return nil }
        var left = String(raw[..<found.range.lowerBound]).trimmingCharacters(in: .whitespaces)
        var right = String(raw[found.range.upperBound...]).trimmingCharacters(in: .whitespaces)
        var label: String?
        if let colon = right.range(of: " : ") ?? right.range(of: ":") {
            label = String(right[colon.upperBound...]).trimmingCharacters(in: .whitespaces)
            right = String(right[..<colon.lowerBound]).trimmingCharacters(in: .whitespaces)
        }
        let leftMul = takeMultiplicity(&left, fromEnd: true)
        let rightMul = takeMultiplicity(&right, fromEnd: false)
        left = cleanEndpoint(left)
        right = cleanEndpoint(right)
        guard !left.isEmpty, !right.isEmpty else { return nil }
        if found.flip {
            return DiagramEdge(
                from: ident(right),
                to: ident(left),
                relation: found.relation,
                label: label,
                fromMultiplicity: rightMul,
                toMultiplicity: leftMul,
                dashed: found.dashed
            )
        }
        return DiagramEdge(
            from: ident(left),
            to: ident(right),
            relation: found.relation,
            label: label,
            fromMultiplicity: leftMul,
            toMultiplicity: rightMul,
            dashed: found.dashed
        )
    }

    private static func parseMessage(_ raw: String) -> DiagramMessage? {
        let ops: [(String, Bool, Bool)] = [
            ("-->>", true, false),
            ("->>", false, true),
            ("-->", true, false),
            ("->", false, false),
        ]
        for (token, dashed, async) in ops {
            guard let range = raw.range(of: token) else { continue }
            let from = cleanEndpoint(String(raw[..<range.lowerBound]))
            var rest = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            var text = ""
            if let colon = rest.firstIndex(of: ":") {
                text = String(rest[rest.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                rest = String(rest[..<colon]).trimmingCharacters(in: .whitespaces)
            }
            let to = cleanEndpoint(rest)
            guard !from.isEmpty, !to.isEmpty else { return nil }
            return DiagramMessage(from: ident(from), to: ident(to), text: text, dashed: dashed, async: async)
        }
        return nil
    }

    private static func looksLikeDeclaration(_ raw: String, kind: DiagramKind) -> Bool {
        let lower = raw.lowercased()
        let prefixes = [
            "class ", "object ", "package ", "component ", "node ", "artifact ", "actor ",
            "usecase ", "interface ", "part ", "port ", "stereotype ", "state ", "action ", "ref ", "sd ",
        ]
        if prefixes.contains(where: { lower.hasPrefix($0) }) { return true }
        if raw.hasPrefix("[") || raw.hasPrefix("(") { return true }
        if kind == .packageDiagram || kind == .useCaseDiagram { return raw.contains(" ") == false }
        return false
    }

    private static func ensureEndpoint(_ raw: String, kind: DiagramKind, parentId: String?, into doc: inout DiagramDocument) {
        let id = ident(cleanEndpoint(raw))
        if doc.nodes.contains(where: { $0.id == id }) { return }
        if let node = try? declareNode(raw, kind: kind, parentId: parentId) {
            upsert(node, into: &doc)
        }
    }

    private static func ensureControlEndpoint(_ raw: String, kind: DiagramKind, into doc: inout DiagramDocument) {
        if raw == "[*]" { return }
        let id = ident(cleanEndpoint(raw))
        if doc.nodes.contains(where: { $0.id == id }) { return }
        upsert(controlNode(raw, kind: kind, parentId: nil), into: &doc)
    }

    private static func addParticipant(_ name: String, into doc: inout DiagramDocument) {
        let id = ident(name)
        if !doc.participants.contains(id) {
            doc.participants.append(id)
        }
    }

    private static func upsert(_ node: DiagramNode, into doc: inout DiagramDocument) {
        if let i = doc.nodes.firstIndex(where: { $0.id == node.id }) {
            var merged = doc.nodes[i]
            if merged.label.isEmpty { merged.label = node.label }
            if merged.stereotype == nil { merged.stereotype = node.stereotype }
            if merged.compartments.isEmpty { merged.compartments = node.compartments }
            if merged.parentId == nil { merged.parentId = node.parentId }
            if merged.shape == .rectangle { merged.shape = node.shape }
            doc.nodes[i] = merged
        } else {
            doc.nodes.append(node)
        }
    }

    private static func extractStereotype(_ text: inout String) -> String? {
        let patterns = [("«", "»"), ("<<", ">>")]
        for (open, close) in patterns {
            guard let start = text.range(of: open), let end = text.range(of: close), start.upperBound <= end.lowerBound else {
                continue
            }
            let value = String(text[start.upperBound..<end.lowerBound]).trimmingCharacters(in: .whitespaces)
            text.removeSubrange(start.lowerBound..<end.upperBound)
            text = text.trimmingCharacters(in: .whitespaces)
            return value
        }
        return nil
    }

    private static func takeMultiplicity(_ text: inout String, fromEnd: Bool) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if fromEnd, t.hasSuffix("\""), let start = t.dropLast().lastIndex(of: "\"") {
            let value = String(t[t.index(after: start)..<t.index(before: t.endIndex)])
            text = String(t[..<start]).trimmingCharacters(in: .whitespaces)
            return value
        }
        if !fromEnd, t.hasPrefix("\""), let end = t.dropFirst().firstIndex(of: "\"") {
            let value = String(t[t.index(after: t.startIndex)..<end])
            text = String(t[t.index(after: end)...]).trimmingCharacters(in: .whitespaces)
            return value
        }
        text = t
        return nil
    }

    private static func cleanEndpoint(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespaces)
        if t == "[*]" { return t }
        if t.hasPrefix("(") && t.hasSuffix(")") { t = String(t.dropFirst().dropLast()) }
        if t.hasPrefix("[") && t.hasSuffix("]") { t = String(t.dropFirst().dropLast()) }
        return t.trimmingCharacters(in: .whitespaces)
    }

    private static func unwrap(_ raw: String, open: Character, close: Character) -> String {
        var t = raw.trimmingCharacters(in: .whitespaces)
        if t.first == open { t.removeFirst() }
        if t.last == close { t.removeLast() }
        return t.trimmingCharacters(in: .whitespaces)
    }

    private static func ident(_ raw: String) -> String {
        cleanEndpoint(raw)
    }

    private static func skipNoise(_ lines: [String], index: inout Int) {
        while index < lines.count {
            let t = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            if t.isEmpty {
                index += 1
                continue
            }
            break
        }
    }

    private static func stripComment(_ line: String) -> String {
        if let range = line.range(of: "//") {
            return String(line[..<range.lowerBound])
        }
        if line.trimmingCharacters(in: .whitespaces).hasPrefix("'") {
            return ""
        }
        return line
    }
}

/// Mermaid frontend reserved on the shared Diagram IR. Parsing is not shipped yet.
public enum MermaidParse {
    public static func parse(_ source: String) throws -> DiagramDocument {
        _ = source
        throw ParseError.message("mermaid is reserved as a Diagram IR entry; use uml: for now")
    }
}
