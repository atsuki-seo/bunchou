import BunchouCore
import BunchouPDF
import Foundation

func err(_ s: String) {
    FileHandle.standardError.write(Data(s.utf8))
}

func out(_ s: String) {
    FileHandle.standardOutput.write(Data(s.utf8))
}

func helpText() -> String {
    """
    usage: bunchou manuscript.bch [-o output.pdf] [--style name] [--style-path directory]
           [--paper A4] [--columns 2]
           [--margin-top 30mm] [--margin-bottom 25mm]
           [--margin-left 20mm] [--margin-right 20mm] [--column-gap 7mm]
           [--dump-layout output.json]
           [-h|--help] [--version]

    """
}

func printHelp() -> Never {
    out(helpText())
    exit(0)
}

func usageError(_ message: String? = nil) -> Never {
    if let message {
        err("\(message)\n")
    }
    err(helpText())
    exit(2)
}

func fail(_ message: String) -> Never {
    err("\(message)\n")
    exit(1)
}

func readableError(_ error: Error) -> String {
    let ns = error as NSError
    if ns.domain == NSCocoaErrorDomain, ns.code == NSFileReadNoSuchFileError {
        if let path = ns.userInfo[NSFilePathErrorKey] as? String {
            return "cannot read manuscript \(path): no such file"
        }
        return "cannot read manuscript: no such file"
    }
    if let parse = error as? ParseError {
        return parse.description
    }
    let text = ns.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
    if !text.isEmpty, text != ns.domain {
        return text
    }
    return String(describing: error)
}

let knownPapers: Set<String> = [
    "a4", "letter", "us letter", "us-letter", "b5", "jis-b5",
]

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty { usageError() }
var input: String?
var output = "output.pdf"
var options = LayoutOptions()
var cliStyle: String?
var stylePaths: [String] = []
var dumpLayoutPath: String?

var i = 0
while i < args.count {
    let a = args[i]
    func next() -> String {
        i += 1
        guard i < args.count else { usageError("\(a) needs a value") }
        return args[i]
    }
    switch a {
    case "-o", "--output": output = next()
    case "--style": cliStyle = next()
    case "--style-path": stylePaths.append(next())
    case "--paper":
        let paper = next()
        guard knownPapers.contains(paper.lowercased()) else {
            usageError("--paper needs A4, Letter, US Letter, US-Letter, B5, or JIS-B5")
        }
        options.paper = paper
    case "--columns":
        let raw = next()
        guard let columns = Int(raw), columns >= 1 else {
            usageError("--columns needs an integer of 1 or more")
        }
        options.columns = columns
    case "--margin-top": options.marginTopMM = parseMM(next(), flag: "--margin-top")
    case "--margin-bottom": options.marginBottomMM = parseMM(next(), flag: "--margin-bottom")
    case "--margin-left": options.marginLeftMM = parseMM(next(), flag: "--margin-left")
    case "--margin-right": options.marginRightMM = parseMM(next(), flag: "--margin-right")
    case "--column-gap": options.columnGapMM = parseMM(next(), flag: "--column-gap")
    case "--dump-layout": dumpLayoutPath = next()
    case "-h", "--help": printHelp()
    case "--version":
        out("bunchou \(BunchouCLI.version)\n")
        exit(0)
    default:
        if a.hasPrefix("-") { usageError("unknown option \(a)") }
        input = a
    }
    i += 1
}

guard let input else { usageError() }
ResourceLocator.setManuscriptPath(input)
let fontResolve = FontLocator.resolve()
guard case .success(let set) = fontResolve else {
    if case .failure(let failure) = fontResolve {
        err("font not found (\(failure.role.rawValue)): \(failure.message)\n")
        err("Place the pinned font files in fonts/ beside the manuscript, the current directory, or the bunchou binary.\n")
    }
    exit(1)
}

guard FileManager.default.fileExists(atPath: input) else {
    fail("cannot read manuscript \(input): no such file")
}

do {
    if !stylePaths.isEmpty {
        StyleRegistry.extraStyleDirectories = stylePaths.map { URL(fileURLWithPath: $0, isDirectory: true) }
        StyleRegistry.resetCaches()
    }
    let source = try String(contentsOfFile: input, encoding: .utf8)
    var manuscript = try Parser.parse(source, path: input)
    let configDefault = BunchouConfig.defaultStyle(manuscriptPath: input)
    try StyleResolution.resolve(&manuscript, cliStyle: cliStyle, configDefaultStyle: configDefault)
    guard let measurer = FontSetMeasurer(set: set) else {
        fail("cannot open fonts")
    }
    let layout = try Typesetter.layout(manuscript, fonts: measurer, options: options)
    if !layout.overfullBoxes.isEmpty {
        for box in layout.overfullBoxes {
            err("warning: overfull \(box.kind) on page \(box.pageIndex + 1) (width \(box.width) > \(box.measureMax))\n")
        }
    }
    if let dumpLayoutPath {
        try dumpLayout(layout, fontSet: set, fonts: measurer, to: dumpLayoutPath)
    }
    try PDFWriter.write(layout, fonts: set, to: URL(fileURLWithPath: output))
    print(output)
} catch {
    err("\(readableError(error))\n")
    let outURL = URL(fileURLWithPath: output)
    if FileManager.default.fileExists(atPath: outURL.path) {
        try? FileManager.default.removeItem(at: outURL)
    }
    exit(1)
}

func parseMM(_ s: String, flag: String) -> Double {
    let trimmed = s.replacingOccurrences(of: "mm", with: "").trimmingCharacters(in: .whitespaces)
    guard let value = Double(trimmed), value.isFinite, value >= 0 else {
        usageError("\(flag) needs a non-negative number, optionally followed by mm")
    }
    return value
}

func jsonEscape(_ s: String) -> String {
    var out = ""
    for u in s.unicodeScalars {
        switch u.value {
        case 0x22: out += "\\\""
        case 0x5C: out += "\\\\"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        default:
            if u.value < 0x20 {
                out += String(format: "\\u%04x", u.value)
            } else {
                out.unicodeScalars.append(u)
            }
        }
    }
    return out
}

func dumpLayout(_ layout: LayoutResult, fontSet: FontSet, fonts: FontSetMeasurer, to path: String) throws {
    var lines: [String] = ["{"]
    lines.append(String(format: "  \"pageWidth\": %.4f,", layout.pageWidth))
    lines.append(String(format: "  \"pageHeight\": %.4f,", layout.pageHeight))
    lines.append("  \"columns\": \(layout.columns),")
    lines.append("  \"blockProgression\": \"\(layout.blockProgression)\",")
    lines.append("  \"fonts\": {")
    for (ri, role) in FontRole.allCases.enumerated() {
        guard let face = fontSet.face(role) else { continue }
        let comma = ri + 1 < FontRole.allCases.count ? "," : ""
        lines.append(
            "    \"\(role.rawValue)\": {\"path\": \"\(jsonEscape(face.path))\", \"faceIndex\": \(face.faceIndex), \"family\": \"\(jsonEscape(face.family))\", \"style\": \"\(jsonEscape(face.style))\", \"sha256\": \"\(face.sha256)\"}\(comma)"
        )
    }
    lines.append("  },")
    lines.append("  \"overfullBoxes\": [")
    for (i, box) in layout.overfullBoxes.enumerated() {
        let comma = i + 1 < layout.overfullBoxes.count ? "," : ""
        lines.append(String(format: "    {\"pageIndex\": %d, \"x\": %.4f, \"y\": %.4f, \"width\": %.4f, \"measureMax\": %.4f, \"kind\": \"%@\"}%@",
                            box.pageIndex, box.x, box.y, box.width, box.measureMax, jsonEscape(box.kind), comma))
    }
    lines.append("  ],")
    lines.append("  \"pages\": [")
    for (pi, page) in layout.pages.enumerated() {
        lines.append("    {\"glyphs\": [")
        let visible = page.glyphs
        for (gi, g) in visible.enumerated() {
            let scalar = g.text.unicodeScalars.first
            let width: Double
            if let scalar {
                width = fonts.advance(of: scalar, size: g.size, role: g.role)
            } else {
                width = 0
            }
            let comma = gi + 1 < visible.count ? "," : ""
            lines.append(String(format: "      {\"text\": \"%@\", \"x\": %.4f, \"y\": %.4f, \"size\": %.4f, \"width\": %.4f, \"ruby\": %@, \"invisible\": %@, \"role\": \"%@\", \"rotationDeg\": %.4f}%@",
                                jsonEscape(g.text), g.x, g.y, g.size, width,
                                g.ruby ? "true" : "false",
                                g.invisible ? "true" : "false",
                                g.role.rawValue, g.rotationDeg, comma))
        }
        let pageComma = pi + 1 < layout.pages.count ? "," : ""
        lines.append("    ]}\(pageComma)")
    }
    lines.append("  ]")
    lines.append("}")
    try lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
}
