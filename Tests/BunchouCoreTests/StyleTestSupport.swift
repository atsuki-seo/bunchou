import Foundation
@testable import BunchouCore

enum StyleTestSupport {
    static let referenceStylesDirectory: URL = {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.lastPathComponent != "Tests", dir.pathComponents.count > 1 {
            dir.deleteLastPathComponent()
        }
        return dir.deletingLastPathComponent().appendingPathComponent("examples/styles", isDirectory: true)
    }()

    static func useReferenceStylesheets() {
        StyleRegistry.extraStyleDirectories = [referenceStylesDirectory]
        StyleRegistry.resetCaches()
    }

}