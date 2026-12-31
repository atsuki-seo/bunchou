import Foundation

enum PictureDecorations {
    private static let ptToCm = 2.54 / 72.0

    static func defaultSnakeAmplitudeCm() -> Double { 1.5 * ptToCm }
    static func defaultSnakeSegmentCm() -> Double { 10 * ptToCm }
    static func defaultBraceAmplitudeCm() -> Double { 5.0 * ptToCm }

    static func morph(_ poly: [PointCM], kind: PathDecorationKind) -> [PointCM] {
        guard poly.count >= 2 else { return poly }
        switch kind {
        case .snake(let amp, let seg):
            return tileMorph(poly, segmentLengthCm: seg, amplitudeCm: amp, snake: true)
        case .zigzag(let amp, let seg):
            return tileMorph(poly, segmentLengthCm: seg, amplitudeCm: amp, snake: false)
        case .brace(let mirror, let raise, let amp):
            return braceAlong(poly, mirror: mirror, raiseCm: raise, amplitudeCm: amp)
        }
    }

  private static func tileMorph(
    _ poly: [PointCM],
    segmentLengthCm: Double,
    amplitudeCm: Double,
    snake: Bool
  ) -> [PointCM] {
    guard segmentLengthCm > 1e-9 else { return poly }
    var result: [PointCM] = []
    for i in 0..<(poly.count - 1) {
      let a = poly[i]
      let b = poly[i + 1]
      let len = hypot(b.x - a.x, b.y - a.y)
      guard len > 1e-9 else { continue }
      let ux = (b.x - a.x) / len
      let uy = (b.y - a.y) / len
      let nx = -uy
      let ny = ux
      var traveled = 0.0
      while traveled < len - 1e-9 {
        let chunk = min(segmentLengthCm, len - traveled)
        let local = snake ? snakePeriod(length: chunk, amplitude: amplitudeCm) : zigzagPeriod(length: chunk, amplitude: amplitudeCm)
        for (idx, lp) in local.enumerated() {
          let wp = PointCM(
            x: a.x + ux * (traveled + lp.x) + nx * lp.y,
            y: a.y + uy * (traveled + lp.x) + ny * lp.y
          )
          if idx == 0, let last = result.last, hypot(last.x - wp.x, last.y - wp.y) < 1e-9 {
            continue
          }
          result.append(wp)
        }
        traveled += chunk
      }
    }
    return result.count >= 2 ? result : poly
  }

  private static func zigzagPeriod(length: Double, amplitude: Double) -> [PointCM] {
    let l = length
    let a = amplitude * 2
    return [
      PointCM(x: 0, y: 0),
      PointCM(x: 0.25 * l, y: a),
      PointCM(x: 0.5 * l, y: 0),
      PointCM(x: 0.75 * l, y: a),
      PointCM(x: l, y: 0),
    ]
  }

  private static func snakePeriod(length: Double, amplitude: Double) -> [PointCM] {
    let l = length
    let a = amplitude
    var pts: [PointCM] = [PointCM(x: 0, y: 0)]
    appendBezier(p0: pts[0], p1: PointCM(x: 0.125 * l, y: 0), p2: PointCM(x: 0.1875 * l, y: a), p3: PointCM(x: 0.3125 * l, y: a), into: &pts)
    appendCosineSine(from: pts.last!, dx: 0.25 * l, amp: -a, into: &pts)
    appendCosineSine(from: pts.last!, dx: 0.25 * l, amp: a, into: &pts)
    appendBezier(
      p0: pts.last!,
      p1: PointCM(x: pts.last!.x + 0.125 * l, y: a),
      p2: PointCM(x: pts.last!.x + 0.1875 * l, y: 0),
      p3: PointCM(x: l, y: 0),
      into: &pts
    )
    return pts
  }

  private static func appendBezier(p0: PointCM, p1: PointCM, p2: PointCM, p3: PointCM, into pts: inout [PointCM], steps: Int = 10) {
    for i in 1...steps {
      let t = Double(i) / Double(steps)
      let u = 1 - t
      let x = u * u * u * p0.x + 3 * u * u * t * p1.x + 3 * u * t * t * p2.x + t * t * t * p3.x
      let y = u * u * u * p0.y + 3 * u * u * t * p1.y + 3 * u * t * t * p2.y + t * t * t * p3.y
      pts.append(PointCM(x: x, y: y))
    }
  }

  private static func appendCosineSine(from start: PointCM, dx: Double, amp: Double, into pts: inout [PointCM], steps: Int = 10) {
    for i in 1...steps {
      let t = Double(i) / Double(steps)
      let x = start.x + dx * t
      let y = start.y + amp * sin(.pi * t)
      pts.append(PointCM(x: x, y: y))
    }
  }

  private static func braceAlong(
    _ poly: [PointCM],
    mirror: Bool,
    raiseCm: Double,
    amplitudeCm: Double
  ) -> [PointCM] {
    guard let a = poly.first, let b = poly.last else { return poly }
    let dx = b.x - a.x
    let dy = b.y - a.y
    let len = hypot(dx, dy)
    guard len > 1e-9 else { return poly }
    let ux = dx / len
    let uy = dy / len
    let nx = -uy
    let ny = ux
    let side = mirror ? -1.0 : 1.0
    let ampAbs = abs(amplitudeCm)
    let aspect = 0.5
    let yc = min(ampAbs, 0.5 * aspect * len)
    let xc = min(ampAbs, 0.5 * abs(aspect * len - len))

    func map(_ lx: Double, _ ly: Double) -> PointCM {
      let lySide = side * (ly + raiseCm)
      return PointCM(
        x: a.x + ux * lx + nx * lySide,
        y: a.y + uy * lx + ny * lySide
      )
    }

    var local: [PointCM] = [PointCM(x: 0, y: 0)]
    appendBezier(
      p0: PointCM(x: 0, y: 0),
      p1: PointCM(x: 0.15 * yc, y: 0.3 * ampAbs),
      p2: PointCM(x: 0.5 * yc, y: 0.5 * ampAbs),
      p3: PointCM(x: yc, y: 0.5 * ampAbs),
      into: &local
    )
    let mid = aspect * len
    appendBezier(
      p0: PointCM(x: yc, y: 0.5 * ampAbs),
      p1: PointCM(x: mid - 0.5 * yc, y: 0.5 * ampAbs),
      p2: PointCM(x: mid - 0.15 * yc, y: 0.7 * ampAbs),
      p3: PointCM(x: mid, y: ampAbs),
      into: &local
    )
    appendBezier(
      p0: PointCM(x: mid, y: ampAbs),
      p1: PointCM(x: mid + 0.15 * yc, y: 0.7 * ampAbs),
      p2: PointCM(x: len - 0.5 * xc, y: 0.5 * ampAbs),
      p3: PointCM(x: len - xc, y: 0.5 * ampAbs),
      into: &local
    )
    appendBezier(
      p0: PointCM(x: len - xc, y: 0.5 * ampAbs),
      p1: PointCM(x: len - 0.5 * xc, y: 0.5 * ampAbs),
      p2: PointCM(x: len - 0.15 * xc, y: 0.3 * ampAbs),
      p3: PointCM(x: len, y: 0),
      into: &local
    )
    return local.map { map($0.x, $0.y) }
  }

  static func parseDecorationBody(_ body: String) -> PathDecorationKind? {
    let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    var parts: [String] = []
    var current = ""
    var depth = 0
    for ch in trimmed {
      if ch == "," && depth == 0 {
        parts.append(current.trimmingCharacters(in: .whitespaces))
        current = ""
        continue
      }
      if ch == "(" { depth += 1 }
      if ch == ")" { depth -= 1 }
      current.append(ch)
    }
    if !current.isEmpty {
      parts.append(current.trimmingCharacters(in: .whitespaces))
    }
    guard let head = parts.first?.lowercased() else { return nil }
    var amplitudeCm: Double?
    var segmentCm: Double?
    var raiseCm: Double = 0
    var mirror = false
    for part in parts.dropFirst() {
      let lower = part.lowercased()
      if lower == "mirror" {
        mirror = true
        continue
      }
      if let eq = part.firstIndex(of: "=") {
        let key = String(part[..<eq]).trimmingCharacters(in: .whitespaces).lowercased()
        let val = String(part[part.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
        if let cm = parseDimensionString(val) {
          switch key {
          case "amplitude": amplitudeCm = cm
          case "segment length": segmentCm = cm
          case "raise": raiseCm = cm
          default: break
          }
        }
      }
    }
    switch head {
    case "snake":
      return .snake(
        amplitudeCm: amplitudeCm ?? defaultSnakeAmplitudeCm(),
        segmentLengthCm: segmentCm ?? defaultSnakeSegmentCm()
      )
    case "zigzag":
      return .zigzag(
        amplitudeCm: amplitudeCm ?? defaultSnakeAmplitudeCm(),
        segmentLengthCm: segmentCm ?? defaultSnakeSegmentCm()
      )
    case "brace":
      return .brace(
        mirror: mirror,
        raiseCm: raiseCm,
        amplitudeCm: amplitudeCm ?? defaultBraceAmplitudeCm()
      )
    default:
      return nil
    }
  }

  private static func parseDimensionString(_ raw: String) -> Double? {
    let s = raw.trimmingCharacters(in: .whitespaces)
    guard !s.isEmpty else { return nil }
    let units: [(suffix: String, cmPerUnit: Double)] = [
      ("mm", 0.1),
      ("cm", 1.0),
      ("pt", ptToCm),
      ("in", 2.54),
    ]
    for u in units {
      if s.hasSuffix(u.suffix) {
        let num = String(s.dropLast(u.suffix.count))
        guard let v = Double(num) else { return nil }
        return v * u.cmPerUnit
      }
    }
    if let v = Double(s) { return v * ptToCm }
    return nil
  }
}