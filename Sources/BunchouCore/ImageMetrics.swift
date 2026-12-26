import Foundation

/// 図の画素寸法。組版の判断に使い、PDF の書き出しには依存しない。
public enum ImageMetrics {
    public static func pixels(of path: String) -> (width: Int, height: Int)? {
        guard let url = resolve(path), let data = try? Data(contentsOf: url) else { return nil }
        if let png = pngSize(data) { return png }
        if let jpeg = jpegSize(data) { return jpeg }
        if data.starts(with: [0x25, 0x50, 0x44, 0x46]) { return pdfSize(path) }
        return nil
    }

    public static func isPDF(_ path: String) -> Bool {
        path.lowercased().hasSuffix(".pdf")
    }

    static func pdfSize(_ path: String) -> (width: Int, height: Int)? {
        guard let url = resolve(path) else { return nil }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/pdfinfo")
        proc.arguments = [url.path]
        let out = Pipe()
        proc.standardOutput = out
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch { return nil }
        let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        for line in text.split(separator: "\n") where line.contains("Page size:") {
            let parts = line.split(separator: " ")
            // Page size: 231.87 x 123.33 pts
            if let xi = parts.firstIndex(of: "x"), xi > 0, xi + 1 < parts.count,
               let w = Double(parts[xi - 1]), let h = Double(parts[xi + 1]) {
                return (Int(w.rounded()), Int(h.rounded()))
            }
        }
        return nil
    }

    static func resolve(_ path: String) -> URL? {
        let candidates = [
            path,
            FileManager.default.currentDirectoryPath + "/" + path,
            "/home/atsuki/Projects/bunchou/" + path,
        ]
        for c in candidates where FileManager.default.fileExists(atPath: c) {
            return URL(fileURLWithPath: c)
        }
        return nil
    }

    static func pngSize(_ data: Data) -> (width: Int, height: Int)? {
        guard data.count >= 24, data.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) else { return nil }
        let w = Int(data[16]) << 24 | Int(data[17]) << 16 | Int(data[18]) << 8 | Int(data[19])
        let h = Int(data[20]) << 24 | Int(data[21]) << 16 | Int(data[22]) << 8 | Int(data[23])
        guard w > 0, h > 0 else { return nil }
        return (w, h)
    }

    static func jpegSize(_ data: Data) -> (width: Int, height: Int)? {
        guard data.count > 4, data[0] == 0xFF, data[1] == 0xD8 else { return nil }
        var i = 2
        while i + 8 < data.count {
            if data[i] != 0xFF {
                i += 1
                continue
            }
            let marker = data[i + 1]
            if marker == 0xD8 || marker == 0xD9 {
                i += 2
                continue
            }
            let len = Int(data[i + 2]) << 8 | Int(data[i + 3])
            if marker == 0xC0 || marker == 0xC1 || marker == 0xC2 {
                let h = Int(data[i + 5]) << 8 | Int(data[i + 6])
                let w = Int(data[i + 7]) << 8 | Int(data[i + 8])
                guard w > 0, h > 0 else { return nil }
                return (w, h)
            }
            i += 2 + max(len, 0)
        }
        return nil
    }
}
