import Foundation

public enum PlotCurveKind: Sendable, Equatable {
    case identity
    case sin
}

public struct PlotTablePoint: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum PlotData: Sendable, Equatable {
    case sampled(domainStart: Double, domainEnd: Double, samples: Int, kind: PlotCurveKind)
    case table(rows: [PlotTablePoint])
    case file(relativePath: String)
}

public struct PlotSpec: Sendable, Equatable {
    public var data: PlotData

    public init(data: PlotData) {
        self.data = data
    }
}

public enum PicturePlotResources {
    /// Directory for resolving `plot file {…}` paths (corpus root in tests).
    nonisolated(unsafe) public static var dataRoot: URL?
}

enum PicturePlot {
    static func points(for spec: PlotSpec, transform: Affine2D) throws -> [PointCM] {
        switch spec.data {
        case .sampled(let domainStart, let domainEnd, let samples, let kind):
            return sample(domainStart: domainStart, domainEnd: domainEnd, samples: samples, kind: kind, transform: transform)
        case .table(rows: let rows):
            return rows.map { transform.apply(PointCM(x: $0.x, y: $0.y)) }
        case .file(let relativePath):
            let url = try resolvePlotFile(relativePath)
            let text = try String(contentsOf: url, encoding: .utf8)
            let rows = try parseWhitespaceTable(text)
            return rows.map { transform.apply(PointCM(x: $0.x, y: $0.y)) }
        }
    }

    static func resolvePlotFile(_ relativePath: String) throws -> URL {
        if let root = PicturePlotResources.dataRoot {
            let rooted = root.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: rooted.path) {
                return rooted
            }
        }
        if let resolved = ResourceLocator.resolveURL(relativePath) {
            return resolved
        }
        throw PicturePlotError.missingDataRoot(relativePath)
    }

    static func parseWhitespaceTable(_ text: String) throws -> [PlotTablePoint] {
        var rows: [PlotTablePoint] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("%") { continue }
            let parts = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard parts.count >= 2,
                  let x = Double(parts[0]),
                  let y = Double(parts[1]) else {
                throw PicturePlotError.invalidTableLine(String(line))
            }
            rows.append(PlotTablePoint(x: x, y: y))
        }
        guard rows.count >= 2 else { throw PicturePlotError.tooFewTableRows }
        return rows
    }

    private static func sample(
        domainStart: Double,
        domainEnd: Double,
        samples: Int,
        kind: PlotCurveKind,
        transform: Affine2D
    ) -> [PointCM] {
        let n = max(samples, 2)
        var pts: [PointCM] = []
        for i in 0..<n {
            let t = Double(i) / Double(n - 1)
            let x = domainStart + (domainEnd - domainStart) * t
            let y: Double
            switch kind {
            case .identity: y = x
            case .sin: y = sin(x)
            }
            pts.append(transform.apply(PointCM(x: x, y: y)))
        }
        return pts
    }
}

public enum PicturePlotError: Error, Sendable {
    case missingDataRoot(String)
    case invalidTableLine(String)
    case tooFewTableRows
}