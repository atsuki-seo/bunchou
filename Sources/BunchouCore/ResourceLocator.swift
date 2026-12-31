import Foundation

/// Finds fonts, helper scripts, and figure files without a machine-specific checkout path.
public enum ResourceLocator {
    private static let manuscriptKey = "bunchou.manuscriptDirectory"

    public static var manuscriptDirectory: String? {
        get { Thread.current.threadDictionary[manuscriptKey] as? String }
        set {
            if let newValue {
                Thread.current.threadDictionary[manuscriptKey] = newValue
            } else {
                Thread.current.threadDictionary.removeObject(forKey: manuscriptKey)
            }
        }
    }

    public static func setManuscriptPath(_ path: String) {
        manuscriptDirectory = URL(fileURLWithPath: path).deletingLastPathComponent().path
    }

    public static func resolve(_ path: String) -> String? {
        candidates(for: path).first { FileManager.default.fileExists(atPath: $0) }
    }

    public static func resolveURL(_ path: String) -> URL? {
        resolve(path).map { URL(fileURLWithPath: $0) }
    }

    static func candidates(for path: String) -> [String] {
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
        if let executableDirectory = executableDirectory() {
            add((executableDirectory as NSString).appendingPathComponent(path))
            var dir = URL(fileURLWithPath: executableDirectory, isDirectory: true)
            for _ in 0 ..< 12 {
                if directoryContainsFontsOrTools(dir) {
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
        let proc = "/proc/self/exe"
        if let dest = try? FileManager.default.destinationOfSymbolicLink(atPath: proc) {
            return URL(fileURLWithPath: dest).deletingLastPathComponent().path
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
