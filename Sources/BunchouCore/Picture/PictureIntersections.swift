import Foundation

public enum NamedPathPrimitive: Sendable, Equatable {
    case segment(from: PointCM, to: PointCM)
    case circle(center: PointCM, radius: Double)
}

public struct NamedPathGeometry: Sendable, Equatable {
    public var primitives: [NamedPathPrimitive]
}

public enum PictureIntersections {
  public static func firstIntersection(_ a: [PointCM], _ b: [PointCM]) -> PointCM? {
    findFirstIntersection(
      geometryFromPolyline(a, explicitCircle: nil),
      geometryFromPolyline(b, explicitCircle: nil)
    )
  }

  public static func findFirstIntersection(
    _ a: NamedPathGeometry,
    _ b: NamedPathGeometry
  ) -> PointCM? {
    var hits: [PointCM] = []
    for pa in a.primitives {
      for pb in b.primitives {
        hits.append(contentsOf: intersect(pa, pb))
      }
    }
    return dedupe(hits).first
  }

  private static func dedupe(_ pts: [PointCM]) -> [PointCM] {
    var out: [PointCM] = []
    for p in pts {
      if !out.contains(where: { hypot($0.x - p.x, $0.y - p.y) < 1e-6 }) {
        out.append(p)
      }
    }
    return out
  }

  private static func intersect(_ a: NamedPathPrimitive, _ b: NamedPathPrimitive) -> [PointCM] {
    switch (a, b) {
    case (.segment(let a0, let a1), .segment(let b0, let b1)):
      if let p = segSeg(a0, a1, b0, b1) { return [p] }
      return []
    case (.segment(let a0, let a1), .circle(let c, let r)):
      return lineCircle(a0, a1, center: c, radius: r)
    case (.circle(let c, let r), .segment(let b0, let b1)):
      return lineCircle(b0, b1, center: c, radius: r)
    case (.circle(let c1, let r1), .circle(let c2, let r2)):
      return circleCircle(c1, r1, c2, r2)
    }
  }

  private static func segSeg(_ a0: PointCM, _ a1: PointCM, _ b0: PointCM, _ b1: PointCM) -> PointCM? {
    let x1 = a0.x, y1 = a0.y, x2 = a1.x, y2 = a1.y
    let x3 = b0.x, y3 = b0.y, x4 = b1.x, y4 = b1.y
    let den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
    if abs(den) < 1e-12 { return nil }
    let t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
    let u = -((x1 - x2) * (y1 - y3) - (y1 - y2) * (x1 - x3)) / den
    if t < -1e-9 || t > 1 + 1e-9 || u < -1e-9 || u > 1 + 1e-9 { return nil }
    return PointCM(x: x1 + t * (x2 - x1), y: y1 + t * (y2 - y1))
  }

  private static func lineCircle(
    _ a: PointCM, _ b: PointCM, center c: PointCM, radius r: Double
  ) -> [PointCM] {
    let dx = b.x - a.x, dy = b.y - a.y
    let fx = a.x - c.x, fy = a.y - c.y
    let A = dx * dx + dy * dy
    if A < 1e-14 { return [] }
    let B = 2 * (fx * dx + fy * dy)
    let Cc = fx * fx + fy * fy - r * r
    let disc = B * B - 4 * A * Cc
    if disc < 0 { return [] }
    let s = sqrt(disc)
    var out: [PointCM] = []
    for t in [( -B - s) / (2 * A), ( -B + s) / (2 * A)] {
      if t >= -1e-9 && t <= 1 + 1e-9 {
        out.append(PointCM(x: a.x + t * dx, y: a.y + t * dy))
      }
    }
    return out
  }

  private static func circleCircle(
    _ c1: PointCM, _ r1: Double, _ c2: PointCM, _ r2: Double
  ) -> [PointCM] {
    let dx = c2.x - c1.x, dy = c2.y - c1.y
    let d = hypot(dx, dy)
    if d < 1e-9 || d > r1 + r2 + 1e-9 || d < abs(r1 - r2) - 1e-9 { return [] }
    let a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
    let h2 = r1 * r1 - a * a
    if h2 < 0 { return [] }
    let h = sqrt(max(0, h2))
    let px = c1.x + a * dx / d
    let py = c1.y + a * dy / d
  let rx = -dy * h / d, ry = dx * h / d
    return [
      PointCM(x: px + rx, y: py + ry),
      PointCM(x: px - rx, y: py - ry),
    ]
  }

  public static func geometryFromPolyline(_ pts: [PointCM], explicitCircle: (center: PointCM, radius: Double)?) -> NamedPathGeometry {
    if let c = explicitCircle {
      return NamedPathGeometry(primitives: [.circle(center: c.center, radius: c.radius)])
    }
    guard pts.count >= 2 else { return NamedPathGeometry(primitives: []) }
    guard pts.count >= 2 else {
      return NamedPathGeometry(primitives: [])
    }
    var segs: [NamedPathPrimitive] = []
    for i in 1..<pts.count {
      segs.append(.segment(from: pts[i - 1], to: pts[i]))
    }
    return NamedPathGeometry(primitives: segs)
  }
}