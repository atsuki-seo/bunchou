import Foundation

public enum PictureMeasure {
    public static func bboxCentimeters(for source: String) throws -> DrawingBBox {
        let picture = try PictureParse.parsePictureSource(source)
        return PictureLower.lower(picture).bbox
    }

    public static func bboxMatches(_ bbox: DrawingBBox, expected: DrawingBBox, tolerancePt: Double) -> Bool {
        let tolCm = tolerancePt * 2.54 / 72
        func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= tolCm }
        return close(bbox.minX, expected.minX)
            && close(bbox.minY, expected.minY)
            && close(bbox.maxX, expected.maxX)
            && close(bbox.maxY, expected.maxY)
    }
}