import BunchouCore
import Foundation

public enum PDFWriter {
    public static func write(_ layout: LayoutResult, fontPath: String, to url: URL) throws {
        guard let set = FontLocator.defaultSet(japanese: fontPath) else {
            throw ParseError.message("フォントセットを作れない")
        }
        try write(layout, fonts: set, to: url)
    }

    public static func write(_ layout: LayoutResult, fonts: FontSet, to url: URL) throws {
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }

        var objects: [Data] = []
        func add(_ s: String) -> Int {
            objects.append(Data(s.utf8))
            return objects.count
        }
        func addRaw(_ d: Data) -> Int {
            objects.append(d)
            return objects.count
        }
        func addStream(dict: String, data: Data) -> Int {
            var d = Data()
            d.append(Data("<< \(dict) /Length \(data.count) >>\nstream\n".utf8))
            d.append(data)
            d.append(Data("\nendstream".utf8))
            objects.append(d)
            return objects.count
        }

        _ = add("<< /Type /Catalog /Pages 2 0 R >>")
        _ = add("<< /Type /Pages /Kids [] /Count 0 >>")

        var used: [FontRole: [UInt32: Unicode.Scalar]] = [:]
        for p in layout.pages {
            for g in p.glyphs {
                for s in g.text.unicodeScalars {
                    used[g.role, default: [:]][s.value] = s
                }
            }
        }

        struct EmbeddedFont {
            var fontId: Int
            var cidForScalar: [UInt32: Int]
        }
        var embedded: [FontRole: EmbeddedFont] = [:]
        var fontIndex = 1
        for role in FontRole.allCases {
            guard let path = fonts.path(role) else { continue }
            let scalars = (used[role] ?? [:]).keys.sorted().compactMap { used[role]?[$0] }
            if scalars.isEmpty && role != .jpSerif { continue }
            let subsetURL = work.appendingPathComponent("subset-\(role.rawValue).otf")
            let mapURL = work.appendingPathComponent("map-\(role.rawValue).json")
            try subsetFont(fontPath: path, scalars: scalars.isEmpty ? [Unicode.Scalar(0x20)!] : scalars, outFont: subsetURL, outMap: mapURL)
            let fontData = try Data(contentsOf: subsetURL)
            let loaded = try loadMap(mapURL)
            var cidForScalar: [UInt32: Int] = [:]
            var widthForCID: [Int: Int] = [0: 1000]
            for s in scalars {
                if let e = loaded.map[s.value] {
                    cidForScalar[s.value] = e.cid
                    widthForCID[e.cid] = e.w
                }
            }
            let toUnicode = makeToUnicode(cidForScalar)
            let toUniId = addStream(dict: "", data: Data(toUnicode.utf8))
            let tag = subsetFontTag(fontIndex)
            fontIndex += 1
            let fontFileId: Int
            let subtype: String
            if loaded.kind == "ttf" {
                fontFileId = addStream(dict: "/Length1 \(fontData.count)", data: fontData)
                subtype = "CIDFontType2"
            } else {
                fontFileId = addStream(dict: "/Subtype /OpenType", data: fontData)
                subtype = "CIDFontType0"
            }
            let wEntries = widthForCID.keys.sorted().map { "\($0) [\(widthForCID[$0]!)]" }.joined(separator: " ")
            let descriptorId = add("""
            << /Type /FontDescriptor /FontName /\(tag)+\(role.rawValue) /Flags 36 \
            /FontBBox [-200 -300 1200 1000] /ItalicAngle 0 /Ascent 880 /Descent -200 \
            /CapHeight 700 /StemV 80 /\(loaded.kind == "ttf" ? "FontFile2" : "FontFile3") \(fontFileId) 0 R >>
            """)
            let cidExtra = loaded.kind == "ttf" ? "/CIDToGIDMap /Identity" : ""
            let cidId = add("""
            << /Type /Font /Subtype /\(subtype) /BaseFont /\(tag)+\(role.rawValue) \
            /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> \
            /FontDescriptor \(descriptorId) 0 R /DW 1000 /W [\(wEntries)] \(cidExtra) >>
            """)
            let fontId = add("""
            << /Type /Font /Subtype /Type0 /BaseFont /\(tag)+\(role.rawValue) \
            /Encoding /Identity-H /DescendantFonts [\(cidId) 0 R] /ToUnicode \(toUniId) 0 R >>
            """)
            embedded[role] = EmbeddedFont(fontId: fontId, cidForScalar: cidForScalar)
        }

        var pageIds: [Int] = []
        var imageXObject: [String: (id: Int, w: Int, h: Int)] = [:]
        var formXObject: [String: Int] = [:]
        let bleedOffset = layout.pageBoxes.pdfContentOffsetPt
        for page in layout.pages {
            var xobjects: [String] = []
            var content = ""
            if bleedOffset > 0.0001 {
                content += String(format: "q 1 0 0 1 %.2f %.2f cm\n", bleedOffset, bleedOffset)
            }
            for (ii, im) in page.images.enumerated() {
                if im.pdf {
                    if formXObject[im.path] == nil {
                        if let formId = try embedForm(path: im.path, work: work, objects: &objects) {
                            formXObject[im.path] = formId
                        }
                    }
                    if let id = formXObject[im.path] {
                        let name = "Fm\(ii + 1)"
                        xobjects.append("/\(name) \(id) 0 R")
                        if let px = ImageMetrics.pixels(of: im.path) {
                            let sx = im.width / Double(max(px.width, 1))
                            let sy = im.height / Double(max(px.height, 1))
                            content += String(format: "q %.4f 0 0 %.4f %.2f %.2f cm /%@ Do Q\n", sx, sy, im.x, im.y, name)
                        } else {
                            content += String(format: "q 1 0 0 1 %.2f %.2f cm /%@ Do Q\n", im.x, im.y, name)
                        }
                    }
                } else {
                    if imageXObject[im.path] == nil, let prepared = try prepareImage(im.path, work: work) {
                        let filter = prepared.jpeg ? " /Filter /DCTDecode" : ""
                        let imgId = addStream(
                            dict: "/Type /XObject /Subtype /Image /Width \(prepared.w) /Height \(prepared.h) /ColorSpace /DeviceRGB /BitsPerComponent 8\(filter)",
                            data: prepared.data
                        )
                        imageXObject[im.path] = (imgId, prepared.w, prepared.h)
                    }
                    if let xo = imageXObject[im.path] {
                        let name = "Im\(ii + 1)"
                        xobjects.append("/\(name) \(xo.id) 0 R")
                        content += String(format: "q %.2f 0 0 %.2f %.2f %.2f cm /%@ Do Q\n", im.width, im.height, im.x, im.y, name)
                    } else {
                        content += String(format: "0.6 w %.2f %.2f %.2f %.2f re S\n", im.x, im.y, im.width, im.height)
                    }
                }
            }
            content += "BT\n"
            var currentFont = ""
            var currentSize = -1.0
            func emitClip(_ clip: [[(x: Double, y: Double)]]) {
                guard !clip.isEmpty else { return }
                content += "q\n"
                for poly in clip where poly.count >= 3 {
                    let p0 = poly[0]
                    content += String(format: "%.2f %.2f m\n", p0.x, p0.y)
                    for p in poly.dropFirst() {
                        content += String(format: "%.2f %.2f l\n", p.x, p.y)
                    }
                    content += "h\nW n\n"
                }
            }
            for g in page.glyphs {
                guard let scalar = g.text.unicodeScalars.first else { continue }
                let role = embedded[g.role] != nil ? g.role : .jpSerif
                guard let font = embedded[role] ?? embedded[.jpSerif] else { continue }
                guard let cid = font.cidForScalar[scalar.value] else { continue }
                if !g.clip.isEmpty {
                    content += "ET\n"
                    emitClip(g.clip)
                    content += "BT\n"
                    currentFont = ""
                    currentSize = -1
                }
                if g.invisible {
                    content += "3 Tr\n"
                } else {
                    content += "0 Tr\n"
                }
                if let c = g.color {
                    content += String(format: "%.3f %.3f %.3f rg\n", c.0, c.1, c.2)
                } else {
                    content += "0 0 0 rg\n"
                }
                let fontName = "F\(role.rawValue)"
                if fontName != currentFont || abs(g.size - currentSize) > 0.01 {
                    content += String(format: "/%@ %.2f Tf\n", fontName, max(g.size, 1))
                    currentFont = fontName
                    currentSize = g.size
                }
                if abs(g.rotationDeg) > 0.01 {
                    let rad = g.rotationDeg * .pi / 180
                    let c = cos(rad)
                    let s = sin(rad)
                    content += String(format: "%.4f %.4f %.4f %.4f %.2f %.2f Tm\n<%04X> Tj\n", c, s, -s, c, g.x, g.y, cid)
                } else {
                    content += String(format: "1 0 0 1 %.2f %.2f Tm\n<%04X> Tj\n", g.x, g.y, cid)
                }
                if !g.clip.isEmpty {
                    content += "ET\nQ\nBT\n"
                    currentFont = ""
                    currentSize = -1
                }
            }
            content += "ET\n0 Tr\n0 0 0 RG\n"
            var shadingDict = ""
            var patternDict = ""
            var extGStateDict = ""
            var shadingIndex = 0
            var patternIndex = 0
            var extGStateIndex = 0
            for fill in page.fills where fill.points.count >= 3 {
                emitClip(fill.clip)
                let p0 = fill.points[0]
                var pathOps = String(format: "%.2f %.2f m\n", p0.x, p0.y)
                for p in fill.points.dropFirst() {
                    pathOps += String(format: "%.2f %.2f l\n", p.x, p.y)
                }
                pathOps += "h\n"
                switch fill.paint {
                case .solid:
                    content += "0 0 0 rg\n"
                    content += pathOps + "f\n"
                case .shade(let kind):
                    shadingIndex += 1
                    let name = "Sh\(shadingIndex)"
                    let (shObj, coords) = makeAxialOrRadialShading(kind: kind, points: fill.points, add: add)
                    shadingDict += "/\(name) \(shObj) 0 R "
                    content += pathOps + "W n\n"
                    content += String(format: "/\(name) sh\n")
                    _ = coords
                case .pattern(let tile, let color):
                    patternIndex += 1
                    let name = "P\(patternIndex)"
                    let patObj = makeTilingPattern(tile: tile, color: color, addStream: addStream)
                    patternDict += "/\(name) \(patObj) 0 R "
                    content += "/Pattern cs /\(name) scn\n"
                    content += pathOps + "f\n"
                case .fading(let color, let fading):
                    extGStateIndex += 1
                    shadingIndex += 1
                    let gsName = "GS\(extGStateIndex)"
                    let shName = "MaskSh\(shadingIndex)"
                    let maskKind = PictureFadingCatalog.maskShade(for: fading)
                    let (maskSh, _) = makeGrayShading(kind: maskKind, points: fill.points, add: add)
                    let maskForm = makeLuminosityMaskForm(
                        shadingId: maskSh,
                        shadingName: shName,
                        points: fill.points,
                        addStream: addStream
                    )
                    let gs = add("""
                    << /Type /ExtGState /SMask << /Type /Mask /S /Luminosity /G \(maskForm) 0 R >> /AIS false >>
                    """)
                    extGStateDict += "/\(gsName) \(gs) 0 R "
                    content += "/\(gsName) gs\n"
                    content += String(format: "%.3f %.3f %.3f rg\n", color.r, color.g, color.b)
                    content += pathOps + "f\n"
                    _ = gs
                }
                if !fill.clip.isEmpty {
                    content += "Q\n"
                }
            }
            content += "0 0 0 RG\n"
            for r in page.rules {
                emitClip(r.clip)
                if r.dashed { content += "[1.5 1.2] 0 d\n" } else { content += "[] 0 d\n" }
                let y2 = r.y2 ?? r.y
                content += String(format: "%.2f w\n%.2f %.2f m %.2f %.2f l S\n", r.thickness, r.x1, r.y, r.x2, y2)
                if !r.clip.isEmpty {
                    content += "Q\n"
                }
            }
            if bleedOffset > 0.0001 {
                content += "Q\n"
            }
            let contentId = addStream(dict: "", data: Data(content.utf8))
            var fontDict = ""
            for (role, font) in embedded {
                fontDict += "/F\(role.rawValue) \(font.fontId) 0 R "
            }
            let xoDict = xobjects.isEmpty ? "" : "/XObject << \(xobjects.joined(separator: " ")) >>"
            let shDict = shadingDict.isEmpty ? "" : "/Shading << \(shadingDict)>>"
            let patRes = patternDict.isEmpty ? "" : "/Pattern << \(patternDict)>>"
            let gsRes = extGStateDict.isEmpty ? "" : "/ExtGState << \(extGStateDict)>>"
            let media = layout.pageBoxes.pdfMediaBox()
            let trim = layout.pageBoxes.pdfTrimBox()
            let bleed = layout.pageBoxes.pdfBleedBox()
            let boxFields = """
            /MediaBox [\(fmt(media[0])) \(fmt(media[1])) \(fmt(media[2])) \(fmt(media[3]))] \
            /TrimBox [\(fmt(trim[0])) \(fmt(trim[1])) \(fmt(trim[2])) \(fmt(trim[3]))] \
            /BleedBox [\(fmt(bleed[0])) \(fmt(bleed[1])) \(fmt(bleed[2])) \(fmt(bleed[3]))]
            """
            let pageId = add("""
            << /Type /Page /Parent 2 0 R \(boxFields) \
            /Resources << /Font << \(fontDict) >> \(xoDict) \(shDict) \(patRes) \(gsRes) >> /Contents \(contentId) 0 R >>
            """)
            pageIds.append(pageId)
        }

        let kids = pageIds.map { "\($0) 0 R" }.joined(separator: " ")
        objects[1] = Data("<< /Type /Pages /Kids [\(kids)] /Count \(pageIds.count) >>".utf8)

        var out = Data()
        out.append(Data("%PDF-1.7\n".utf8))
        out.append(contentsOf: [0x25, 0x80, 0x80, 0x80, 0x80, 0x0A])
        var offsets = [0]
        for (i, obj) in objects.enumerated() {
            offsets.append(out.count)
            out.append(Data("\(i + 1) 0 obj\n".utf8))
            out.append(obj)
            out.append(Data("\nendobj\n".utf8))
        }
        let xref = out.count
        out.append(Data("xref\n0 \(objects.count + 1)\n".utf8))
        out.append(Data("0000000000 65535 f \n".utf8))
        for i in 1...objects.count {
            out.append(Data(String(format: "%010d 00000 n \n", offsets[i]).utf8))
        }
        out.append(Data("trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n".utf8))
        try out.write(to: url)
    }

    static func fmt(_ v: Double) -> String { String(format: "%.2f", v) }

    /// PDF subset tag: six uppercase letters + `+` + base name (poppler treats A–Z only).
    static func subsetFontTag(_ index: Int) -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        var value = max(0, index - 1)
        var chars: [Character] = []
        for _ in 0 ..< 6 {
            chars.append(alphabet[value % 26])
            value /= 26
        }
        return String(chars.reversed())
    }

    static func subsetFont(fontPath: String, scalars: [Unicode.Scalar], outFont: URL, outMap: URL) throws {
        let unicodes = scalars.map { String(format: "U+%04X", $0.value) }.joined(separator: ",")
        let script = helperPath("tools/subset_map.py")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = [script, fontPath, unicodes.isEmpty ? "U+0020" : unicodes, outFont.path, outMap.path]
        let err = Pipe()
        proc.standardError = err
        proc.standardOutput = Pipe()
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let msg = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw ParseError.message("フォントのサブセットに失敗: \(msg)")
        }
    }

    static func helperPath(_ rel: String) -> String {
        let name = (rel as NSString).lastPathComponent
        let candidates = [
            rel,
            FileManager.default.currentDirectoryPath + "/" + rel,
            "/home/atsuki/Projects/bunchou/" + rel,
            "/home/atsuki/Projects/bunchou/tools/" + name,
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0) } ?? candidates[0]
    }

    struct MapEntry { var cid: Int; var w: Int }
    struct LoadedMap { var kind: String; var map: [UInt32: MapEntry] }

    static func loadMap(_ url: URL) throws -> LoadedMap {
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let kind = obj["kind"] as? String ?? "cff"
        let raw = obj["map"] as? [String: [String: Int]] ?? [:]
        var out: [UInt32: MapEntry] = [:]
        for (k, v) in raw {
            if let uni = UInt32(k), let cid = v["cid"], let w = v["w"] {
                out[uni] = MapEntry(cid: cid, w: w)
            }
        }
        return LoadedMap(kind: kind, map: out)
    }

    static func makeToUnicode(_ map: [UInt32: Int]) -> String {
        var lines = [
            "/CIDInit /ProcSet findresource begin",
            "12 dict begin",
            "begincmap",
            "/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def",
            "/CMapName /Adobe-Identity-UCS def",
            "/CMapType 2 def",
            "1 begincodespacerange",
            "<0000> <FFFF>",
            "endcodespacerange",
        ]
        let pairs = map.sorted { $0.value < $1.value }
        var i = 0
        while i < pairs.count {
            let chunk = Array(pairs[i..<min(i + 100, pairs.count)])
            lines.append("\(chunk.count) beginbfchar")
            for (scalar, cid) in chunk {
                lines.append(String(format: "<%04X> <%@>", cid, utf16Hex(scalar)))
            }
            lines.append("endbfchar")
            i += 100
        }
        lines += ["endcmap", "CMapName currentdict /CMap defineresource pop", "end", "end"]
        return lines.joined(separator: "\n")
    }

    struct PreparedImage { var data: Data; var w: Int; var h: Int; var jpeg: Bool }

    static func prepareImage(_ path: String, work: URL) throws -> PreparedImage? {
        let resolved: String
        if FileManager.default.fileExists(atPath: path) {
            resolved = path
        } else {
            let alt = FileManager.default.currentDirectoryPath + "/" + path
            guard FileManager.default.fileExists(atPath: alt) else { return nil }
            resolved = alt
        }
        let jpg = work.appendingPathComponent(UUID().uuidString + ".jpg")
        let meta = work.appendingPathComponent(UUID().uuidString + ".json")
        let script = helperPath("tools/image_jpeg.py")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = [script, resolved, jpg.path, meta.path]
        try proc.run()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0,
              let raw = try? Data(contentsOf: meta),
              let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              (obj["ok"] as? Bool) == true,
              let w = obj["width"] as? Int,
              let h = obj["height"] as? Int,
              w > 0, h > 0 else { return nil }
        let format = obj["format"] as? String ?? "jpeg"
        if format == "rgb", let path = obj["path"] as? String, let data = try? Data(contentsOf: URL(fileURLWithPath: path)) {
            return PreparedImage(data: data, w: w, h: h, jpeg: false)
        }
        guard let data = try? Data(contentsOf: jpg) else { return nil }
        return PreparedImage(data: data, w: w, h: h, jpeg: true)
    }

    static func embedForm(path: String, work: URL, objects: inout [Data]) throws -> Int? {
        func add(_ s: String) -> Int {
            objects.append(Data(s.utf8))
            return objects.count
        }
        func addStream(_ dict: String, _ data: Data) -> Int {
            var d = Data()
            d.append(Data("<< \(dict) /Length \(data.count) >>\nstream\n".utf8))
            d.append(data)
            d.append(Data("\nendstream".utf8))
            objects.append(d)
            return objects.count
        }
        let resolved: String
        if FileManager.default.fileExists(atPath: path) {
            resolved = path
        } else {
            let alt = FileManager.default.currentDirectoryPath + "/" + path
            guard FileManager.default.fileExists(atPath: alt) else { return nil }
            resolved = alt
        }
        let metaURL = work.appendingPathComponent(UUID().uuidString + "-form.json")
        let formWork = work.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: formWork, withIntermediateDirectories: true)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = [helperPath("tools/pdf_form.py"), resolved, metaURL.path, formWork.path]
        try proc.run()
        proc.waitUntilExit()
        guard let raw = try? Data(contentsOf: metaURL),
              let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              (obj["ok"] as? Bool) == true,
              let bbox = obj["bbox"] as? [Double], bbox.count == 4,
              let contentPath = obj["content"] as? String,
              let content = try? Data(contentsOf: URL(fileURLWithPath: contentPath))
        else { return nil }

        let dumped = obj["objects"] as? [[String: Any]] ?? []
        var pending: [(old: Int, dict: String, stream: Data?)] = []
        for item in dumped {
            guard let oid = item["id"] as? Int, let dict = item["dict"] as? String else { continue }
            var stream: Data? = nil
            if let sp = item["stream"] as? String {
                stream = try? Data(contentsOf: URL(fileURLWithPath: sp))
            }
            pending.append((oid, dict, stream))
        }
        var reserved: [Int: Int] = [:]
        for p in pending {
            reserved[p.old] = add("<< >>")
        }
        func remap(_ dict: String) -> String {
            var s = dict
            for old in reserved.keys.sorted(by: >) {
                let pattern = "(?<![0-9])\(old) 0 R"
                s = s.replacingOccurrences(of: pattern, with: "\(reserved[old]!) 0 R", options: .regularExpression)
            }
            return s
        }
        for p in pending {
            let dict = remap(p.dict)
            let newId = reserved[p.old]!
            if let stream = p.stream {
                var inner = dict.trimmingCharacters(in: .whitespacesAndNewlines)
                if inner.hasPrefix("<<") { inner = String(inner.dropFirst(2)) }
                if inner.hasSuffix(">>") { inner = String(inner.dropLast(2)) }
                var d = Data()
                d.append(Data("<< \(inner) /Length \(stream.count) >>\nstream\n".utf8))
                d.append(stream)
                d.append(Data("\nendstream".utf8))
                objects[newId - 1] = d
            } else {
                objects[newId - 1] = Data(dict.utf8)
            }
        }
        var resources = (obj["resourcesInline"] as? String) ?? "<< >>"
        resources = remap(resources)
        return addStream(
            "/Type /XObject /Subtype /Form /BBox [\(bbox.map { String(format: "%.2f", $0) }.joined(separator: " "))] /Resources \(resources)",
            content
        )
    }

    static func utf16Hex(_ scalar: UInt32) -> String {
        if scalar <= 0xFFFF { return String(format: "%04X", scalar) }
        let v = scalar - 0x10000
        let hi = 0xD800 + (v >> 10)
        let lo = 0xDC00 + (v & 0x3FF)
        return String(format: "%04X%04X", hi, lo)
    }

    static func fillBBox(_ points: [(x: Double, y: Double)]) -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for p in points {
            minX = min(minX, p.x)
            minY = min(minY, p.y)
            maxX = max(maxX, p.x)
            maxY = max(maxY, p.y)
        }
        return (minX, minY, maxX, maxY)
    }

    static func rgbTriplet(_ c: RGBColor) -> String {
        String(format: "%.3f %.3f %.3f", c.r, c.g, c.b)
    }

    static func grayLevel(_ c: RGBColor) -> Double {
        (c.r + c.g + c.b) / 3.0
    }

    static func makeGrayShading(
        kind: ShadePaintKind,
        points: [(x: Double, y: Double)],
        add: (String) -> Int
    ) -> (Int, String) {
        let bb = fillBBox(points)
        func fn(_ a: RGBColor, _ b: RGBColor) -> Int {
            add("""
            << /FunctionType 2 /Domain [0 1] /C0 [\(fmt(grayLevel(a)))] /C1 [\(fmt(grayLevel(b)))] /N 1 >>
            """)
        }
        switch kind {
        case .axialVertical(let top, let bottom):
            let f = fn(top, bottom)
            let sh = add("""
            << /Type /Shading /ShadingType 2 /ColorSpace /DeviceGray \
            /Coords [\(fmt(bb.minX)) \(fmt(bb.maxY)) \(fmt(bb.minX)) \(fmt(bb.minY))] /Function \(f) 0 R >>
            """)
            return (sh, "")
        case .axialHorizontal(let left, let right):
            let f = fn(left, right)
            let sh = add("""
            << /Type /Shading /ShadingType 2 /ColorSpace /DeviceGray \
            /Coords [\(fmt(bb.minX)) \(fmt(bb.minY)) \(fmt(bb.maxX)) \(fmt(bb.minY))] /Function \(f) 0 R >>
            """)
            return (sh, "")
        case .radial(let inner, let outer):
            let f = fn(inner, outer)
            let cx = (bb.minX + bb.maxX) / 2
            let cy = (bb.minY + bb.maxY) / 2
            let r = max(bb.maxX - bb.minX, bb.maxY - bb.minY) / 2
            let sh = add("""
            << /Type /Shading /ShadingType 3 /ColorSpace /DeviceGray \
            /Coords [\(fmt(cx)) \(fmt(cy)) 0 \(fmt(cx)) \(fmt(cy)) \(fmt(r))] /Function \(f) 0 R >>
            """)
            return (sh, "")
        }
    }

    static func makeLuminosityMaskForm(
        shadingId: Int,
        shadingName: String,
        points: [(x: Double, y: Double)],
        addStream: (String, Data) -> Int
    ) -> Int {
        let bb = fillBBox(points)
        let w = bb.maxX - bb.minX
        let h = bb.maxY - bb.minY
        let stream = """
        q
        \(fmt(bb.minX)) \(fmt(bb.minY)) \(fmt(w)) \(fmt(h)) re W n
        /\(shadingName) sh
        Q
        """
        let res = "/Resources << /Shading << /\(shadingName) \(shadingId) 0 R >> >>"
        return addStream(
            "/Type /XObject /Subtype /Form /BBox [\(fmt(bb.minX)) \(fmt(bb.minY)) \(fmt(bb.maxX)) \(fmt(bb.maxY))] /Group << /S /Transparency >> \(res)",
            Data(stream.utf8)
        )
    }

    static func makeAxialOrRadialShading(
        kind: ShadePaintKind,
        points: [(x: Double, y: Double)],
        add: (String) -> Int
    ) -> (Int, String) {
        let bb = fillBBox(points)
        switch kind {
        case .axialVertical(let top, let bottom):
            let fn = add("""
            << /FunctionType 2 /Domain [0 1] /C0 [\(rgbTriplet(top))] /C1 [\(rgbTriplet(bottom))] /N 1 >>
            """)
            let sh = add("""
            << /Type /Shading /ShadingType 2 /ColorSpace /DeviceRGB \
            /Coords [\(fmt(bb.minX)) \(fmt(bb.maxY)) \(fmt(bb.minX)) \(fmt(bb.minY))] /Function \(fn) 0 R >>
            """)
            return (sh, "")
        case .axialHorizontal(let left, let right):
            let fn = add("""
            << /FunctionType 2 /Domain [0 1] /C0 [\(rgbTriplet(left))] /C1 [\(rgbTriplet(right))] /N 1 >>
            """)
            let sh = add("""
            << /Type /Shading /ShadingType 2 /ColorSpace /DeviceRGB \
            /Coords [\(fmt(bb.minX)) \(fmt(bb.minY)) \(fmt(bb.maxX)) \(fmt(bb.minY))] /Function \(fn) 0 R >>
            """)
            return (sh, "")
        case .radial(let inner, let outer):
            let fn = add("""
            << /FunctionType 2 /Domain [0 1] /C0 [\(rgbTriplet(inner))] /C1 [\(rgbTriplet(outer))] /N 1 >>
            """)
            let cx = (bb.minX + bb.maxX) / 2
            let cy = (bb.minY + bb.maxY) / 2
            let r = max(bb.maxX - bb.minX, bb.maxY - bb.minY) / 2
            let sh = add("""
            << /Type /Shading /ShadingType 3 /ColorSpace /DeviceRGB \
            /Coords [\(fmt(cx)) \(fmt(cy)) 0 \(fmt(cx)) \(fmt(cy)) \(fmt(r))] /Function \(fn) 0 R >>
            """)
            return (sh, "")
        }
    }

    static func makeTilingPattern(
        tile: PatternTile,
        color: RGBColor?,
        addStream: (String, Data) -> Int
    ) -> Int {
        let ink = color ?? RGBColor(r: 0, g: 0, b: 0)
        let cmToPt = 72.0 / 2.54
        func pt(_ cm: Double) -> Double { cm * cmToPt }
        var stream = String(format: "%.3f %.3f %.3f RG\n", ink.r, ink.g, ink.b)
        if tile.lineWidth > 0, !tile.strokes.isEmpty {
            stream += String(format: "%.5f w\n", pt(tile.lineWidth))
            for s in tile.strokes {
                stream += String(format: "%.5f %.5f m %.5f %.5f l\n", pt(s.x1), pt(s.y1), pt(s.x2), pt(s.y2))
            }
            stream += "S\n"
        }
        for d in tile.dots {
            stream += String(format: "%.3f %.3f %.3f rg\n", ink.r, ink.g, ink.b)
            stream += String(format: "%.5f %.5f %.5f %.5f re f\n", pt(d.cx - d.radius), pt(d.cy - d.radius), pt(d.radius * 2), pt(d.radius * 2))
        }

        let matrix = patternTileMatrix(xShift: pt(tile.xShift), yShift: pt(tile.yShift), angleDegrees: tile.angleDegrees)
        let dict = """
        /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 2 \
        /BBox [\(fmt(pt(tile.bboxMinX))) \(fmt(pt(tile.bboxMinY))) \(fmt(pt(tile.bboxMaxX))) \(fmt(pt(tile.bboxMaxY)))] \
        /XStep \(fmt(pt(tile.xStep))) /YStep \(fmt(pt(tile.yStep))) /Matrix [\(matrix)] /Resources << >>
        """
        return addStream(dict, Data(stream.utf8))
    }

    private static func patternTileMatrix(xShift: Double, yShift: Double, angleDegrees: Double) -> String {
        if xShift == 0, yShift == 0, angleDegrees == 0 {
            return "1 0 0 1 0 0"
        }
        let rad = angleDegrees * .pi / 180
        let c = cos(rad)
        let s = sin(rad)
        let a = c
        let b = s
        let c2 = -s
        let d = c
        let e = xShift
        let f = yShift
        return String(format: "%.6f %.6f %.6f %.6f %.6f %.6f", a, b, c2, d, e, f)
    }
}
