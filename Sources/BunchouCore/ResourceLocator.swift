import CFont
import Foundation

/// Finds fonts, helper scripts, and figure files without a machine-specific checkout path.
public struct ResourceLocator: Sendable {
    public var manuscriptDirectory: String?

    public init(manuscriptDirectory: String? = nil) {
        self.manuscriptDirectory = manuscriptDirectory
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var storedCurrent = ResourceLocator()

    public static var current: ResourceLocator {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storedCurrent
        }
        set {
            lock.lock()
            storedCurrent = newValue
            lock.unlock()
        }
    }

    public static var manuscriptDirectory: String? {
        get { current.manuscriptDirectory }
        set {
            var locator = current
            locator.manuscriptDirectory = newValue
            current = locator
        }
    }

    public static func setManuscriptPath(_ path: String) {
        manuscriptDirectory = URL(fileURLWithPath: path).deletingLastPathComponent().path
    }

    public static func resolve(_ path: String) -> String? {
        if let resources = ParserContext.current?.resources {
            return resources.resolve(path)
        }
        return current.resolve(path)
    }

    public static func resolveURL(_ path: String) -> URL? {
        resolve(path).map { URL(fileURLWithPath: $0) }
    }

    public func resolve(_ path: String) -> String? {
        candidates(for: path).first { FileManager.default.fileExists(atPath: $0) }
    }

    public func resolveURL(_ path: String) -> URL? {
        resolve(path).map { URL(fileURLWithPath: $0) }
    }

    func candidates(for path: String) -> [String] {
        var out: [String] = []
        func add(_ candidate: String) {
            if !candidate.isEmpty, !out.contains(candidate) {
                out.append(candidate)
            }
        }

        add(path)
        let cwd = FileManager.default.currentDirectoryPath
        add((cwd as NSString).appendingPathComponent(path))
        if let manuscriptDirectory {
            add((manuscriptDirectory as NSString).appendingPathComponent(path))
        }
        if let executableDirectory = Self.executableDirectory() {
            add((executableDirectory as NSString).appendingPathComponent(path))
            var dir = URL(fileURLWithPath: executableDirectory, isDirectory: true)
            for _ in 0 ..< 12 {
                if Self.directoryContainsFontsOrTools(dir) {
                    add(dir.appendingPathComponent(path).path)
                }
                let parent = dir.deletingLastPathComponent()
                if parent.path == dir.path { break }
                dir = parent
            }
        }
        return out
    }

    private static func executableDirectory() -> String? {
        var buf = [CChar](repeating: 0, count: 4096)
        if cf_executable_path(&buf, 4096) == 0 {
            return URL(fileURLWithPath: String(cString: buf)).deletingLastPathComponent().path
        }
        let arg0 = CommandLine.arguments.first ?? ""
        guard !arg0.isEmpty else { return nil }
        return URL(fileURLWithPath: arg0).deletingLastPathComponent().path
    }

    private static func directoryContainsFontsOrTools(_ dir: URL) -> Bool {
        var isDir: ObjCBool = false
        let fonts = dir.appendingPathComponent("fonts").path
        if FileManager.default.fileExists(atPath: fonts, isDirectory: &isDir), isDir.boolValue {
            return true
        }
        isDir = false
        let tools = dir.appendingPathComponent("tools").path
        return FileManager.default.fileExists(atPath: tools, isDirectory: &isDir) && isDir.boolValue
    }
}
