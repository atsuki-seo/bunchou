import BunchouCore
import Foundation

public enum PDFWriter {
    public static func write(_ layout: LayoutResult, fontPath: String, to url: URL) throws {
        let used = collectScalars(layout)
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("bunchou-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let subsetURL = work.appendingPathComponent("subset.otf")
        let mapURL = work.appendingPathComponent("map.json")
        try subsetFont(fontPath: fontPath, scalars: used, outFont: subsetURL, outMap: mapURL)
        let fontData = try Data(contentsOf: subsetURL)
        let map = try loadMap(mapURL)

        var objects: [Data] = []
        func add(_ s: String) -> Int {
            objects.append(Data(s.utf8))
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

        var cidForScalar: [UInt32: Int] = [:]
        var widthForCID: [Int: Int] = [0: 1000]
        for s in used {
            if let e = map[s.value] {
                cidForScalar[s.value] = e.cid
                widthForCID[e.cid] = e.w
            }
        }

        let toUnicode = makeToUnicode(cidForScalar)
        let toUniId = addStream(dict: "", data: Data(toUnicode.utf8))
        let fontFileId = addStream(dict: "/Subtype /OpenType", data: fontData)

        let wEntries = widthForCID.keys.sorted().map { "\($0) [\(widthForCID[$0]!)]" }.joined(separator: " ")
        let descriptorId = add("""
        << /Type /FontDescriptor /FontName /BCDEFG+NotoSerifJP-Regular /Flags 4 \
        /FontBBox [-100 -200 1100 900] /ItalicAngle 0 /Ascent 880 /Descent -120 \
        /CapHeight 700 /StemV 80 /FontFile3 \(fontFileId) 0 R >>
        """)
        let cidId = add("""
        << /Type /Font /Subtype /CIDFontType0 /BaseFont /BCDEFG+NotoSerifJP-Regular \
        /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> \
        /FontDescriptor \(descriptorId) 0 R /DW 1000 /W [\(wEntries)] >>
        """)
        let fontId = add("""
        << /Type /Font /Subtype /Type0 /BaseFont /BCDEFG+NotoSerifJP-Regular \
        /Encoding /Identity-H /DescendantFonts [\(cidId) 0 R] /ToUnicode \(toUniId) 0 R >>
        """)

        var pageIds: [Int] = []
        var imageXObject: [String: (id: Int, w: Int, h: Int)] = [:]
        for page in layout.pages {
            var xobjects: [String] = []
            var content = ""
            for (ii, im) in page.images.enumerated() {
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
            content += "BT\n"
            for g in page.glyphs {
                guard let scalar = g.text.unicodeScalars.first else { continue }
                let cid = cidForScalar[scalar.value] ?? 0
                if g.invisible {
                    content += "3 Tr\n"
                } else {
                    content += "0 Tr\n"
                }
                content += String(format: "/F1 %.2f Tf\n1 0 0 1 %.2f %.2f Tm\n<%04X> Tj\n", max(g.size, 1), g.x, g.y, cid)
            }
            content += "ET\n0 Tr\n"
            for r in page.rules {
                content += String(format: "0.6 w\n%.2f %.2f m %.2f %.2f l S\n", r.x1, r.y, r.x2, r.y)
            }
            let contentId = addStream(dict: "", data: Data(content.utf8))
            let xoDict = xobjects.isEmpty ? "" : "/XObject << \(xobjects.joined(separator: " ")) >>"
            let pageId = add("""
            << /Type /Page /Parent 2 0 R /MediaBox [0 0 \(fmt(layout.pageWidth)) \(fmt(layout.pageHeight))] \
            /Resources << /Font << /F1 \(fontId) 0 R >> \(xoDict) >> /Contents \(contentId) 0 R >>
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

    static func collectScalars(_ layout: LayoutResult) -> [Unicode.Scalar] {
        var set: [UInt32: Unicode.Scalar] = [:]
        for p in layout.pages {
            for g in p.glyphs {
                for s in g.text.unicodeScalars { set[s.value] = s }
            }
        }
        return set.keys.sorted().compactMap { set[$0] }
    }

    static func subsetFont(fontPath: String, scalars: [Unicode.Scalar], outFont: URL, outMap: URL) throws {
        let unicodes = scalars.map { String(format: "U+%04X", $0.value) }.joined(separator: ",")
        let script = helperPath()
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

    static func helperPath() -> String {
        let candidates = [
            "tools/subset_map.py",
            FileManager.default.currentDirectoryPath + "/tools/subset_map.py",
            "/home/atsuki/Projects/bunchou/tools/subset_map.py",
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0) } ?? candidates[0]
    }

    struct MapEntry { var cid: Int; var w: Int }

    static func loadMap(_ url: URL) throws -> [UInt32: MapEntry] {
        let data = try Data(contentsOf: url)
        let raw = try JSONSerialization.jsonObject(with: data) as? [String: [String: Int]] ?? [:]
        var out: [UInt32: MapEntry] = [:]
        for (k, v) in raw {
            if let uni = UInt32(k), let cid = v["cid"], let w = v["w"] {
                out[uni] = MapEntry(cid: cid, w: w)
            }
        }
        return out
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
        let script = [
            "tools/image_jpeg.py",
            FileManager.default.currentDirectoryPath + "/tools/image_jpeg.py",
            "/home/atsuki/Projects/bunchou/tools/image_jpeg.py",
        ].first { FileManager.default.fileExists(atPath: $0) } ?? "tools/image_jpeg.py"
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

    static func utf16Hex(_ scalar: UInt32) -> String {
        if scalar <= 0xFFFF { return String(format: "%04X", scalar) }
        let v = scalar - 0x10000
        let hi = 0xD800 + (v >> 10)
        let lo = 0xDC00 + (v & 0x3FF)
        return String(format: "%04X%04X", hi, lo)
    }
}
