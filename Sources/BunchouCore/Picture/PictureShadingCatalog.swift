import Foundation

enum PictureShadingCatalog {
    static func resolve(_ name: String) -> ShadeKind? {
        switch name.trimmingCharacters(in: .whitespaces).lowercased() {
        case "axis":
            return .axialHorizontal(
                left: RGBColor(r: 1, g: 1, b: 0),
                right: RGBColor(r: 1, g: 0, b: 0)
            )
        case "ball color", "ball":
            return .radial(
                inner: RGBColor(r: 1, g: 1, b: 1),
                outer: RGBColor(r: 0.2, g: 0.4, b: 1)
            )
        default:
            return nil
        }
    }
}