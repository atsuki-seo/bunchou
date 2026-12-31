import Foundation

extension PictureParse.Parser {
        mutating func parseDatavisualization() throws -> PictureElement {
            try consumeCommand("datavisualization")
            skipSpace()
            var spec = DatavisSpec()
            if i < chars.count, chars[i] == "[" {
                i += 1
                while i < chars.count, chars[i] != "]" {
                    skipSpace()
                    if peek("scientific axes") {
                        i += "scientific axes".count
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as scatter") {
                        i += "visualize as scatter".count
                        spec.styles.append(.scatter)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as line") {
                        i += "visualize as line".count
                        spec.styles.append(.line)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("visualize as bar") || peek("visualize as rectangles") {
                        if peek("visualize as rectangles") {
                            i += "visualize as rectangles".count
                        } else {
                            i += "visualize as bar".count
                        }
                        spec.styles.append(.bar)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("x axis") || peek("y axis") {
                        let axis: Character = peek("x axis") ? "x" : "y"
                        i += axis == "x" ? "x axis".count : "y axis".count
                        skipSpace()
                        guard i < chars.count, chars[i] == "=" else { break }
                        i += 1
                        skipSpace()
                        let inner = try parseBraceContent()
                        applyDatavisAxis(axis, inner, into: &spec)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("x=") || peek("y=") {
                        let axis = chars[i]
                        i += 1
                        guard i < chars.count, chars[i] == "=" else { break }
                        i += 1
                        let inner = try parseBraceContent()
                        applyDatavisAxis(axis, inner, into: &spec)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            guard peekBareKeyword("data") else {
                throw PictureParseError.unexpected("datavisualization missing data")
            }
            i += 4
            skipSpace()
            let body = try parseBraceGroup()
            spec.points = parseDatavisDataRows(body)
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .datavis(spec)
        }

        mutating func applyDatavisAxis(_ axis: Character, _ inner: String, into spec: inout DatavisSpec) {
            var minV: Double?
            var maxV: Double?
            var stepV: Double?
            let flat = inner.replacingOccurrences(of: "{", with: ",").replacingOccurrences(of: "}", with: ",")
            for part in flat.split(separator: ",") {
                let s = String(part).trimmingCharacters(in: .whitespaces)
                guard let eq = s.firstIndex(of: "=") else { continue }
                let key = String(s[..<eq]).trimmingCharacters(in: .whitespaces)
                let val = String(s[s.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                guard let v = Double(val) else { continue }
                switch key {
                case "min", "min value": minV = v
                case "max", "max value": maxV = v
                case "step": stepV = v
                default: break
                }
            }
            if axis == "x" {
                if let v = minV { spec.xMin = v }
                if let v = maxV { spec.xMax = v }
                if let v = stepV { spec.xStep = v }
            } else if axis == "y" {
                if let v = minV { spec.yMin = v }
                if let v = maxV { spec.yMax = v }
                if let v = stepV { spec.yStep = v }
            }
        }

        func parseDatavisDataRows(_ body: String) -> [DatavisPoint] {
            var rows: [DatavisPoint] = []
            for line in body.split(whereSeparator: \.isNewline) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.hasPrefix("x") { continue }
                let cols = trimmed.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
                guard cols.count >= 2, let x = Double(cols[0]), let y = Double(cols[1]) else { continue }
                rows.append(DatavisPoint(x: x, y: y))
            }
            return rows
        }

        mutating func parseGraph() throws -> PictureElement {
            try consumeCommand("graph")
            skipSpace()
            var layout: GraphLayoutKind = .chain
            var nodeStyle = GraphNodeStyle()
            if i < chars.count, chars[i] == "[" {
                i += 1
                while i < chars.count, chars[i] != "]" {
                    skipSpace()
                    if peek("layered layout") {
                        i += "layered layout".count
                        layout = .layered
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("simple necklace layout") {
                        i += "simple necklace layout".count
                        layout = .necklace
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("chain") {
                        i += "chain".count
                        layout = .chain
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("nodes=") {
                        i += "nodes=".count
                        let inner = try parseBraceContent()
                        applyGraphNodeStyle(inner, into: &nodeStyle)
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    if peek("quotes") {
                        i += "quotes".count
                        skipSpace()
                        if i < chars.count, chars[i] == "," { i += 1 }
                        continue
                    }
                    while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            let body = try parseBraceGroup()
            let edges = PictureGraph.parseGraphBody(body)
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .graph(GraphSpec(layout: layout, nodeStyle: nodeStyle, edges: edges))
        }

        mutating func applyGraphNodeStyle(_ inner: String, into style: inout GraphNodeStyle) {
            for part in inner.split(separator: ",") {
                let t = part.trimmingCharacters(in: .whitespaces)
                switch t {
                case "draw": style.draw = true
                case "fill": style.fill = true
                case "circle": style.shape = .circle
                default: break
                }
            }
        }

        mutating func parseTreeBracketOptions() -> (
            growDown: Bool,
            levelDistanceCm: Double,
            siblingDistanceCm: Double,
            nodeDraw: Bool
        ) {
            var growDown = pictureGrowDown
            var levelDistanceCm = pictureLevelDistanceCm
            var siblingDistanceCm = pictureSiblingDistanceCm
            var nodeDraw = false
            guard i < chars.count, chars[i] == "[" else {
                return (growDown, levelDistanceCm, siblingDistanceCm, nodeDraw)
            }
            i += 1
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("grow=down") {
                    i += "grow=down".count
                    growDown = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("grow=up") {
                    i += "grow=up".count
                    growDown = false
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("level distance=") {
                    i += "level distance=".count
                    if let (v, u) = try? parseDimensionValue() {
                        levelDistanceCm = u.toCentimeters(v)
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("sibling distance=") {
                    i += "sibling distance=".count
                    if let (v, u) = try? parseDimensionValue() {
                        siblingDistanceCm = u.toCentimeters(v)
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if peek("draw") {
                    i += "draw".count
                    nodeDraw = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                while i < chars.count, chars[i] != ",", chars[i] != "]" { i += 1 }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            return (growDown, levelDistanceCm, siblingDistanceCm, nodeDraw)
        }

        mutating func parseTreeChildBlock() throws -> TreeChildSpec {
            skipSpace()
            guard peekBareKeyword("child") else {
                throw PictureParseError.unexpected("expected child")
            }
            i += "child".count
            skipSpace()
            let body = try parseBraceGroup()
            var childParser = PictureParse.Parser(chars: Array(body))
            childParser.skipSpace()
            var text = ""
            if childParser.peekCommand("node") {
                try childParser.consumeCommand("node")
                childParser.skipSpace()
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "[" {
                    _ = try childParser.parseNodeBracketOptions()
                    childParser.skipSpace()
                }
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "(" {
                    _ = try childParser.parseParenName()
                    childParser.skipSpace()
                }
                text = try childParser.parseBraceGroup()
            } else if childParser.peekBareKeyword("node") {
                childParser.i += "node".count
                childParser.skipSpace()
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "[" {
                    _ = try childParser.parseNodeBracketOptions()
                    childParser.skipSpace()
                }
                if childParser.i < childParser.chars.count, childParser.chars[childParser.i] == "(" {
                    _ = try childParser.parseParenName()
                    childParser.skipSpace()
                }
                text = try childParser.parseBraceGroup()
            } else {
                text = body.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            var children: [TreeChildSpec] = []
            while childParser.peekBareKeyword("child") {
                children.append(try childParser.parseTreeChildBlock())
            }
            return TreeChildSpec(text: text, children: children)
        }

        mutating func parseTree() throws -> PictureElement {
            try consumeCommand("tree")
            skipSpace()
            let opts = parseTreeBracketOptions()
            skipSpace()
            let rootText = try parseBraceGroup()
            var children: [TreeChildSpec] = []
            while peekBareKeyword("child") {
                children.append(try parseTreeChildBlock())
            }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .tree(
                TreeSpec(
                    rootText: rootText,
                    children: children,
                    growDown: opts.growDown,
                    levelDistanceCm: opts.levelDistanceCm,
                    siblingDistanceCm: opts.siblingDistanceCm,
                    nodeDraw: opts.nodeDraw
                )
            )
        }

        mutating func parseMindmap() throws -> PictureElement {
            try consumeCommand("mindmap")
            skipSpace()
            if i < chars.count, chars[i] == "[" {
                while i < chars.count, chars[i] != "]" { i += 1 }
                if i < chars.count, chars[i] == "]" { i += 1 }
            }
            skipSpace()
            let rootText = try parseBraceGroup()
            var children: [TreeChildSpec] = []
            while peekBareKeyword("child") {
                children.append(try parseTreeChildBlock())
            }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .tree(
                TreeSpec(
                    rootText: rootText,
                    children: children,
                    mindmap: true,
                    mindmapLevelDistanceCm: 5.0,
                    nodeDraw: true
                )
            )
        }

        mutating func parseForeach() throws -> PictureElement {
            try consumeCommand("foreach")
            skipSpace()
            guard i < chars.count, chars[i] == "\\" else {
                throw PictureParseError.unexpected("foreach variable")
            }
            i += 1
            let varStart = i
            while i < chars.count, chars[i].isLetter { i += 1 }
            var variables = [String(chars[varStart..<i])]
            skipSpace()
            if i < chars.count, chars[i] == "/" {
                i += 1
                skipSpace()
                if i < chars.count, chars[i] == "\\" { i += 1 }
                guard i < chars.count, chars[i].isLetter else {
                    throw PictureParseError.unexpected("foreach second variable")
                }
                let v2Start = i
                while i < chars.count, chars[i].isLetter { i += 1 }
                variables.append(String(chars[v2Start..<i]))
                skipSpace()
            }
            guard peek("in") else { throw PictureParseError.unexpected("foreach missing in") }
            i += 2
            skipSpace()
            let listRaw = try parseBraceGroup()
            let rows = parseForeachRows(listRaw, arity: variables.count)
            let bodyText = try parseBraceGroup()
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            return .foreach(ForeachSpec(variables: variables, rows: rows, bodySource: bodyText))
        }

        func parseForeachRows(_ raw: String, arity: Int) -> [[String]] {
            let items = raw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
            var out: [[String]] = []
            var i = 0
            while i < items.count {
                if arity == 1, i + 2 < items.count, items[i + 1] == "..." {
                    if let a = Int(items[i]), let b = Int(items[i + 2]) {
                        if a <= b { for n in a...b { out.append([String(n)]) } }
                        else { for n in stride(from: a, through: b, by: -1) { out.append([String(n)]) } }
                        i += 3
                        continue
                    }
                }
                let parts = items[i].split(separator: "/", omittingEmptySubsequences: false).map {
                    String($0).trimmingCharacters(in: .whitespaces)
                }
                if parts.count == arity {
                    out.append(parts)
                } else if arity == 1 {
                    out.append([items[i]])
                }
                i += 1
            }
            return out
        }

        mutating func parseMatrix() throws -> PictureElement {
            try consumeCommand("matrix")
            let spacing = try parseMatrixBracketOptions()
            let body = try parseBraceGroup()
            let rows = splitMatrixRows(body).map { row in
                row.split(separator: "&", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            }.filter { !$0.isEmpty }
            skipSpace()
            if i < chars.count, chars[i] == ";" { i += 1 }
            skipSpace()
            return .matrix(MatrixOfNodesSpec(
                rows: rows,
                columnSepCm: spacing.columnSepCm,
                rowSepCm: spacing.rowSepCm,
                matrixOfNodes: spacing.matrixOfNodes
            ))
        }

        struct MatrixBracketSpacing {
            var columnSepCm: Double?
            var rowSepCm: Double?
            var matrixOfNodes: Bool = false
        }

        mutating func parseMatrixBracketOptions() throws -> MatrixBracketSpacing {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return MatrixBracketSpacing() }
            i += 1
            var spacing = MatrixBracketSpacing()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key == "matrix of nodes" {
                    spacing.matrixOfNodes = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                i += 1
                let (value, unit) = try parseDimensionValue()
                let cm = unit.toCentimeters(value)
                switch key {
                case "column sep": spacing.columnSepCm = cm
                case "row sep": spacing.rowSepCm = cm
                default: break
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return spacing
        }

        func splitMatrixRows(_ body: String) -> [String] {
            var rows: [String] = []
            var row = ""
            let cs = Array(body)
            var j = 0
            while j < cs.count {
                if cs[j] == "\\", j + 1 < cs.count, cs[j + 1] == "\\" {
                    rows.append(row)
                    row = ""
                    j += 2
                    continue
                }
                row.append(cs[j])
                j += 1
            }
            if !row.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                rows.append(row)
            }
            return rows
        }
}
