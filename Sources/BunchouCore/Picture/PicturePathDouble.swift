import Foundation

enum PicturePathDouble {
  /// TikZ default `double distance` is twice the path line width; corpus stroke width is 0.04 cm.
  static let defaultDistanceCm = 0.08

  static func offsetPolylines(_ poly: [PointCM], distanceCm: Double) -> [[PointCM]] {
    guard poly.count >= 2, distanceCm > 0 else { return [poly] }
    let half = distanceCm / 2
    var left: [PointCM] = []
    var right: [PointCM] = []
    for idx in 0..<poly.count {
      let prev = idx > 0 ? poly[idx - 1] : poly[idx]
      let next = idx + 1 < poly.count ? poly[idx + 1] : poly[idx]
      let vx = next.x - prev.x
      let vy = next.y - prev.y
      let len = hypot(vx, vy)
      guard len > 1e-9 else {
        left.append(poly[idx])
        right.append(poly[idx])
        continue
      }
      let nx = -vy / len
      let ny = vx / len
      let p = poly[idx]
      left.append(PointCM(x: p.x + nx * half, y: p.y + ny * half))
      right.append(PointCM(x: p.x - nx * half, y: p.y - ny * half))
    }
    return [left, right]
  }
}