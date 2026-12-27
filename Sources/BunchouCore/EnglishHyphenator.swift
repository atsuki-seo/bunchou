import Foundation

/// TeX ``hyph-en-us`` Liang patterns (MIT). Bundled as ``HyphenPatterns/hyph-en-us.pat.txt``.
public enum EnglishHyphenator {
    public static let patternSourcePath = "HyphenPatterns/hyph-en-us.pat.txt"

    private static let patterns: [String] = loadPatterns()
    private nonisolated(unsafe) static var loggedSource = false

    public struct Options: Sendable {
        public var enabled: Bool
        public var leftMin: Int
        public var rightMin: Int

        public init(enabled: Bool = true, leftMin: Int = 2, rightMin: Int = 3) {
            self.enabled = enabled
            self.leftMin = leftMin
            self.rightMin = rightMin
        }

        public static let off = Options(enabled: false)
    }

    public static func resolvedPatternPath() -> String {
        if let url = Bundle.module.url(forResource: "hyph-en-us", withExtension: "pat.txt", subdirectory: "HyphenPatterns") {
            return url.path
        }
        return "HyphenPatterns/hyph-en-us.pat.txt (missing)"
    }

    public static func logSourceOnce() {
        guard !loggedSource else { return }
        loggedSource = true
        _ = resolvedPatternPath()
    }

    /// Positions **after** which a discretionary hyphen may occur (index in lowercase word).
    public static func breakIndices(in word: String, options: Options) -> [Int] {
        guard options.enabled else { return [] }
        let lower = word.lowercased()
        guard lower.unicodeScalars.allSatisfy({ Classes.classify($0) == .western && $0 != "-" }) else { return [] }
        guard lower.count >= options.leftMin + options.rightMin + 1 else { return [] }
        let bytes = Array(utf8Pad(lower).utf8)
        var levels = [UInt8](repeating: 0, count: bytes.count + 1)
        for pat in patterns {
            applyPattern(pat, word: bytes, levels: &levels)
        }
        var out: [Int] = []
        for i in 1 ..< lower.count + 1 {
            let levelIdx = i
            guard levelIdx < levels.count, levels[levelIdx] % 2 == 1 else { continue }
            let leftLen = i
            let rightLen = lower.count - i
            if leftLen >= options.leftMin, rightLen >= options.rightMin {
                out.append(i)
            }
        }
        return out
    }

    static func utf8Pad(_ word: String) -> String {
        "." + word + "."
    }

    static func loadPatterns() -> [String] {
        if let url = Bundle.module.url(forResource: "hyph-en-us", withExtension: "pat.txt", subdirectory: "HyphenPatterns"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
                .split(whereSeparator: \.isNewline)
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        return []
    }

    static func applyPattern(_ pattern: String, word: [UInt8], levels: inout [UInt8]) {
        var patBytes = [UInt8]()
        var patLevels = [UInt8]()
        var pending: UInt8 = 0
        for ch in pattern {
            if ch.isNumber, let v = ch.wholeNumberValue, v <= 9 {
                pending = UInt8(v)
            } else {
                patBytes.append(contentsOf: String(ch).utf8)
                patLevels.append(pending)
                pending = 0
            }
        }
        guard !patBytes.isEmpty else { return }
        if pending > 0 {
            patLevels[patLevels.count - 1] = max(patLevels[patLevels.count - 1], pending)
        }
        let n = patBytes.count
        guard n <= word.count else { return }
        var start = 0
        while start + n <= word.count {
            var match = true
            for j in 0 ..< n where word[start + j] != patBytes[j] {
                match = false
                break
            }
            if match {
                for j in 0 ..< n {
                    let pos = start + j
                    let v = patLevels[j]
                    if v > levels[pos] {
                        levels[pos] = v
                    }
                }
            }
            start += 1
        }
    }
}