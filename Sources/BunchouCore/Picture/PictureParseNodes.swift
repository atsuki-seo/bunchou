import Foundation

extension PictureParse.Parser {
        mutating func parseAttachedNodeSegment() throws -> PathSegment {
            let coordinateOnly = try consumePathNodeKeyword()
            let style = try parseAttachedNodeBracketOptions()
            let text = coordinateOnly ? "" : try parseBraceGroup()
            skipSpace()
            return .attachedNode(AttachedNodeSpec(
                pos: style.pos,
                text: text,
                innerSepCm: style.innerSepCm,
                outerSepCm: style.outerSepCm,
                minimumSizeCm: style.minimumSizeCm,
                textAlign: style.textAlign,
                anchor: style.anchor,
                perpOffsetCm: style.perpOffsetCm,
                sloped: style.sloped
            ))
        }

        struct AttachedNodeBracketStyle {
            var pos: Double = 0.5
            var innerSepCm: Double = 0
            var outerSepCm: Double = 0
            var minimumSizeCm: Double?
            var textAlign: NodeTextAlign = .center
            var anchor: NodeAnchor = .center
            var perpOffsetCm: Double = 0
            var sloped: Bool = false
        }

        mutating func parseAttachedNodeBracketOptions() throws -> AttachedNodeBracketStyle {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return AttachedNodeBracketStyle() }
            i += 1
            var style = AttachedNodeBracketStyle()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if i < chars.count, chars[i] == "]" { break }
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key.isEmpty { break }
                if key == "midway" {
                    style.pos = 0.5
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "sloped" {
                    style.sloped = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "above" {
                    style.anchor = .south
                    if i < chars.count, chars[i] == "=" {
                        i += 1
                        let (value, unit) = try parseDimensionValue()
                        style.perpOffsetCm = unit.toCentimeters(value)
                    } else {
                        style.perpOffsetCm = 0.1
                    }
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "pos" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.pos = try parseNumber()
                } else if key == "align" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.textAlign = NodeTextAlign(rawValue: word) ?? .center
                } else if key == "anchor" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.anchor = parseCompassAnchorValue()
                } else if !key.isEmpty {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    let (value, unit) = try parseDimensionValue()
                    let cm = unit.toCentimeters(value)
                    switch key {
                    case "inner sep": style.innerSepCm = cm
                    case "outer sep": style.outerSepCm = cm
                    case "minimum size": style.minimumSizeCm = cm
                    default: break
                    }
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return style
        }

        mutating func parseNode(coordinate: Bool) throws -> PictureElement {
            if coordinate { try consumeCommand("coordinate") }
            else { try consumeCommand("node") }
            var style = try parseNodeBracketOptions()
            var name: String?
            if i < chars.count, chars[i] == "(" {
                name = try parseParenName()
            }
            skipSpace()
            if !style.fitIDs.isEmpty {
                _ = try? parseBraceGroup()
                skipSpace()
                if i < chars.count, chars[i] == ";" { i += 1 }
                return .fitNode(FitNodeSpec(
                    id: name,
                    fitIDs: style.fitIDs,
                    innerSepCm: style.innerSepCm,
                    draw: style.draw,
                    fill: style.fill
                ))
            }
            let at: Coordinate
            if peek("at") {
                i += 2
                skipSpace()
                at = try parseCoordinate()
            } else if style.relativePlacement != nil {
                at = .cartesian(x: 0, y: 0, unit: .centimeter)
            } else if !coordinate, i < chars.count, chars[i] == "{" {
                at = .cartesian(x: 0, y: 0, unit: .centimeter)
            } else {
                throw PictureParseError.unexpected("expected 'at' in node")
            }
            skipSpace()
            if i < chars.count, chars[i] == "[" {
                let extra = try parseNodeBracketOptions()
                if extra.draw { style.draw = true }
                if extra.fill { style.fill = true }
                if extra.dropShadow { style.dropShadow = true }
                if extra.shape != .rectangle { style.shape = extra.shape }
                if extra.minimumSizeCm != nil { style.minimumSizeCm = extra.minimumSizeCm }
                if extra.circleThrough != nil { style.circleThrough = extra.circleThrough }
                if extra.innerSepCm != 0 { style.innerSepCm = extra.innerSepCm }
                if extra.outerSepCm != 0 { style.outerSepCm = extra.outerSepCm }
                style.anchor = extra.anchor != .center ? extra.anchor : style.anchor
            }
            let text = coordinate ? "" : try parseBraceGroup()
            skipSpace()
            if !coordinate, peekBareKeyword("child") {
                var children: [TreeChildSpec] = []
                while peekBareKeyword("child") {
                    children.append(try parseTreeChildBlock())
                }
                skipSpace()
                if i < chars.count, chars[i] == ";" { i += 1 }
                return .tree(
                    TreeSpec(
                        rootText: text,
                        children: children,
                        growDown: pictureGrowDown,
                        levelDistanceCm: pictureMindmap ? 5.0 : pictureLevelDistanceCm,
                        siblingDistanceCm: pictureSiblingDistanceCm,
                        mindmap: pictureMindmap,
                        mindmapLevelDistanceCm: 5.0,
                        nodeDraw: style.draw || pictureMindmap
                    )
                )
            }
            if i < chars.count, chars[i] == ";" { i += 1 }
            var spec = NodeSpec(at: at, text: text, innerSepCm: style.innerSepCm, outerSepCm: style.outerSepCm)
            spec.id = name
            spec.minimumSizeCm = style.minimumSizeCm
            spec.textAlign = style.textAlign
            spec.draw = style.draw
            spec.fill = style.fill
            spec.dropShadow = style.dropShadow
            spec.shape = style.shape
            spec.anchor = style.anchor
            spec.relativePlacement = style.relativePlacement
            spec.circleThrough = style.circleThrough
            return .node(spec)
        }

        mutating func parseRelativeOfValue(direction: NodeRelativeDirection) throws -> NodeRelativePlacement {
            var distanceCm = PictureNodePositioning.defaultNodeDistanceCm
            if i < chars.count, (chars[i].isNumber || chars[i] == ".") {
                let (value, unit) = try parseDimensionValue()
                distanceCm = unit.toCentimeters(value)
                skipSpace()
            }
            guard peek("of") else {
                throw PictureParseError.unexpected("expected 'of' in relative positioning")
            }
            i += 2
            skipSpace()
            let nameStart = i
            while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" {
                i += 1
            }
            let ofNode = String(chars[nameStart..<i]).trimmingCharacters(in: .whitespaces)
            guard !ofNode.isEmpty else {
                throw PictureParseError.unexpected("expected node name after 'of'")
            }
            return NodeRelativePlacement(direction: direction, ofNode: ofNode, distanceCm: distanceCm)
        }

        mutating func parseCompassAnchorValue() -> NodeAnchor {
            skipSpace()
            var words: [String] = []
            while i < chars.count, chars[i] != ",", chars[i] != "]" {
                if chars[i].isWhitespace {
                    i += 1
                    continue
                }
                let start = i
                while i < chars.count, chars[i].isLetter || chars[i] == "_" {
                    i += 1
                }
                if i > start {
                    words.append(String(chars[start..<i]))
                } else {
                    break
                }
            }
            return NodeAnchor.fromCompassPhrase(words.joined(separator: " "))
        }

        struct NodeBracketStyle {
            var innerSepCm: Double = 0
            var outerSepCm: Double = 0
            var minimumSizeCm: Double?
            var textAlign: NodeTextAlign = .center
            var draw: Bool = false
            var fill: Bool = false
            var shape: NodeShapeKind = .rectangle
            var dropShadow: Bool = false
            var anchor: NodeAnchor = .center
            var fitIDs: [String] = []
            var relativePlacement: NodeRelativePlacement?
            var circleThrough: Coordinate?
        }

        mutating func parseNodeBracketOptions() throws -> NodeBracketStyle {
            skipSpace()
            guard i < chars.count, chars[i] == "[" else { return NodeBracketStyle() }
            i += 1
            var style = NodeBracketStyle()
            while i < chars.count, chars[i] != "]" {
                skipSpace()
                if peek("drop shadow") {
                    i += "drop shadow".count
                    style.dropShadow = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                var key = ""
                while i < chars.count, chars[i] != "=", chars[i] != "]", chars[i] != "," {
                    key.append(chars[i])
                    i += 1
                }
                key = key.trimmingCharacters(in: .whitespaces)
                if key.isEmpty {
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                }
                if key == "draw" {
                    style.draw = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "fill" {
                    style.fill = true
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "concept" {
                    style.draw = true
                    style.fill = true
                    style.shape = .circle
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "fit" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    style.fitIDs = try parseFitCoordinateList()
                    continue
                } else if key == "circle through" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    if i < chars.count, chars[i] == "{" {
                        i += 1
                        skipSpace()
                    }
                    style.circleThrough = try parseCoordinate()
                    skipSpace()
                    if i < chars.count, chars[i] == "}" { i += 1 }
                    style.shape = .circle
                    style.innerSepCm = 0
                    style.outerSepCm = 0
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "shape" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.shape = NodeShapeKind(rawValue: word) ?? .rectangle
                } else if let bareShape = NodeShapeKind(rawValue: key) {
                    style.shape = bareShape
                    skipSpace()
                    if i < chars.count, chars[i] == "," { i += 1 }
                    continue
                } else if key == "align" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    let wordStart = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let word = String(chars[wordStart..<i])
                    style.textAlign = NodeTextAlign(rawValue: word) ?? .center
                } else if key == "anchor" {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    style.anchor = parseCompassAnchorValue()
                } else if let direction = NodeRelativeDirection.fromBracketKey(key) {
                    guard i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    skipSpace()
                    style.relativePlacement = try parseRelativeOfValue(direction: direction)
                } else {
                    guard !key.isEmpty, i < chars.count, chars[i] == "=" else { break }
                    i += 1
                    let (value, unit) = try parseDimensionValue()
                    let cm = unit.toCentimeters(value)
                    switch key {
                    case "inner sep": style.innerSepCm = cm
                    case "outer sep": style.outerSepCm = cm
                    case "minimum size": style.minimumSizeCm = cm
                    default: break
                    }
                }
                skipSpace()
                if i < chars.count, chars[i] == "," { i += 1 }
            }
            if i < chars.count, chars[i] == "]" { i += 1 }
            skipSpace()
            return style
        }
}
