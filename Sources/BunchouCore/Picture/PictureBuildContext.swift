import Foundation

struct PictureBuildContext {
    var declaredPatterns: [String: DeclaredPatternDefinition] = [:]
    var namedCoords: [String: PointCM] = [:]
    var nodeBoxes: [String: DrawingBBox] = [:]
    var namedPathPolylines: [String: [PointCM]] = [:]
    var namedPathGeometry: [String: NamedPathGeometry] = [:]

    mutating func registerCoordinate(name: String, at point: PointCM) {
        namedCoords[name] = point
    }

    mutating func registerNodeBox(id: String, box: DrawingBBox) {
        nodeBoxes[id] = box
    }

    mutating func registerNamedPath(name: String, polyline: [PointCM], geometry: NamedPathGeometry) {
        namedPathPolylines[name] = polyline
        namedPathGeometry[name] = geometry
    }

    mutating func registerIntersections(_ spec: NameIntersectionsSpec) {
        guard spec.of.count >= 2 else { return }
        let g0 = namedPathGeometry[spec.of[0]]
            ?? namedPathPolylines[spec.of[0]].map { PictureIntersections.geometryFromPolyline($0, explicitCircle: nil) }
        let g1 = namedPathGeometry[spec.of[1]]
            ?? namedPathPolylines[spec.of[1]].map { PictureIntersections.geometryFromPolyline($0, explicitCircle: nil) }
        guard let a = g0, let b = g1 else { return }
        if let hit = PictureIntersections.findFirstIntersection(a, b) {
            registerCoordinate(name: "\(spec.byPrefix)-1", at: hit)
        }
    }

    func fitHull(ids: [String], innerSepCm: Double) -> DrawingBBox? {
        var hull = DrawingBBox.empty
        for id in ids {
            guard let box = nodeBoxes[id], !box.minX.isInfinite else { return nil }
            hull.union(box)
        }
        if hull.minX.isInfinite { return nil }
        let pad = innerSepCm
        hull.minX -= pad
        hull.minY -= pad
        hull.maxX += pad
        hull.maxY += pad
        return hull
    }
}