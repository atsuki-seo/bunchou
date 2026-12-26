import BunchouCore
import Foundation

struct CaseFile: Decodable {
    var id: String
    var text: String
    var justified: Bool
    var lineWidth: Double
    var geometry: Geom
    var measurement: Meas
    var result: Result
    struct Geom: Decodable { var fontSize: Double; var lineHeight: Double; var linesPerColumn: Int }
    struct Meas: Decodable {
        var hyphenWidth: Double
        var positions: [String: [String: Double]]
        var widths: [String: Double]
    }
    struct Result: Decodable { var lines: [Line] }
    struct Line: Decodable { var location: Int; var length: Int }
}

enum Replay216 {
    static func run(directory: String) throws {
        let dir = URL(fileURLWithPath: directory)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var match = 0, mismatch = 0
        var changed: [String] = []
        for url in files {
            let data = try Data(contentsOf: url)
            let c = try JSONDecoder().decode(CaseFile.self, from: data)
            let ours = layoutLines(c)
            let theirs = c.result.lines.map { "\($0.location):\($0.length)" }
            if ours == theirs {
                match += 1
            } else {
                mismatch += 1
                changed.append(c.id)
            }
        }
        print("216条件 件数=\(files.count) 一致=\(match) 不一致=\(mismatch)")
        if let first = files.first {
            try debug(path: first.path)
        }
        if !changed.isEmpty {
            print("不一致の条件:")
            for id in changed { print("  \(id)") }
        }
    }

    static func debug(path: String) throws {
        let c = try JSONDecoder().decode(CaseFile.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let ours = layoutLines(c)
        let theirs = c.result.lines.map { "\($0.location):\($0.length)" }
        print("debug \(c.id) ours=\(ours.count) recorded=\(theirs.count)")
        print(" ours  ", ours.prefix(8).joined(separator: " "))
        print(" record", theirs.prefix(8).joined(separator: " "))
    }

    static func layoutLines(_ c: CaseFile) -> [String] {
        var lines: [String] = []
        let ns = c.text as NSString
        var start = 0
        let parts = c.text.split(separator: "\n", omittingEmptySubsequences: false)
        for part in parts {
            let para = String(part)
            let len = para.utf16.count
            if len > 0 {
                let key = "\(start):\(len)"
                let positions = c.measurement.positions[key] ?? [:]
                let width = c.measurement.widths[key] ?? 0
                let meas = RecordedPara(size: c.geometry.fontSize, positions: positions, total: width, start: start, text: para)
                let inlines = [Inline.text(para)]
                let items = Typesetter.buildItems(inlines, size: c.geometry.fontSize, measurer: meas, indent: true)
                if let solved = Breaker.solve(items, lineWidth: c.lineWidth) {
                    var utf = start
                    for br in solved.breaks {
                        let loc = utf
                        var length = 0
                        for i in br.start...min(br.end, items.count - 1) {
                            if let g = items[i].glyph, !g.text.isEmpty {
                                length += g.text.utf16.count
                            }
                        }
                        lines.append("\(loc):\(length)")
                        utf += length
                    }
                }
            }
            start += len + 1
        }
        _ = ns
        return lines
    }
}

final class RecordedPara: TextMeasuring, @unchecked Sendable {
    var size: Double
    var positions: [String: Double]
    var total: Double
    var start: Int
    var text: String
    var cursor: Int

    init(size: Double, positions: [String: Double], total: Double, start: Int, text: String) {
        self.size = size
        self.positions = positions
        self.total = total
        self.start = start
        self.text = text
        self.cursor = start
    }

    func advance(of scalar: Unicode.Scalar, size: Double) -> Double {
        let p0 = position(cursor)
        cursor += String(scalar).utf16.count
        let p1 = position(cursor)
        return max(0, p1 - p0) * (size / self.size)
    }

    func position(_ utf16: Int) -> Double {
        if utf16 >= start + text.utf16.count { return total }
        if let p = positions[String(utf16)] { return p }
        return nearestRecordedPosition(before: utf16)
    }

    func nearestRecordedPosition(before utf16: Int) -> Double {
        var k = utf16 - 1
        while k >= start {
            if let p = positions[String(k)] { return p }
            k -= 1
        }
        return 0
    }

    func glyphIndex(of scalar: Unicode.Scalar) -> Int { 0 }
}
