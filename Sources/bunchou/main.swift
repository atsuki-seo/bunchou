import BunchouCore
import BunchouPDF
import Foundation

func err(_ s: String) {
    FileHandle.standardError.write(Data(s.utf8))
}

func usage() -> Never {
    err("""
    使い方: bunchou 原稿.txt [-o 出力.pdf] [--style 名前] [--style-path ディレクトリ] [--paper A4] [--columns 2]
           [--margin-top 30mm] [--margin-bottom 25mm]
           [--margin-left 20mm] [--margin-right 20mm] [--column-gap 7mm]
           [--font フォント.otf]

    """)
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty { usage() }
var input: String?
var output = "output.pdf"
var options = LayoutOptions()
var fontPath = FontLocator.serifJP()
var cliStyle: String?
var stylePaths: [String] = []

var i = 0
while i < args.count {
    let a = args[i]
    func next() -> String {
        i += 1
        guard i < args.count else { usage() }
        return args[i]
    }
    switch a {
    case "-o", "--output": output = next()
    case "--style": cliStyle = next()
    case "--style-path": stylePaths.append(next())
    case "--paper": options.paper = next()
    case "--columns": options.columns = Int(next())
    case "--margin-top": options.marginTopMM = parseMM(next())
    case "--margin-bottom": options.marginBottomMM = parseMM(next())
    case "--margin-left": options.marginLeftMM = parseMM(next())
    case "--margin-right": options.marginRightMM = parseMM(next())
    case "--column-gap": options.columnGapMM = parseMM(next())
    case "--font": fontPath = next()
    case "-h", "--help": usage()
    default:
        if a.hasPrefix("-") { usage() }
        input = a
    }
    i += 1
}

guard let input else { usage() }
ResourceLocator.setManuscriptPath(input)
guard let set = FontLocator.defaultSet(japanese: fontPath) else {
    err("フォントが見つからない。fonts/NotoSerifJP-Regular.otf を置くか --font を指定する。\n")
    exit(1)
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
        err("フォントを開けない\n")
        exit(1)
    }
    let layout = try Typesetter.layout(manuscript, fonts: measurer, options: options)
    if !layout.overfullBoxes.isEmpty {
        for box in layout.overfullBoxes {
            err("warning: overfull \(box.kind) on page \(box.pageIndex + 1) (width \(box.width) > \(box.measureMax))\n")
        }
    }
    try PDFWriter.write(layout, fonts: set, to: URL(fileURLWithPath: output))
    print(output)
} catch {
    err("\(error)\n")
    let outURL = URL(fileURLWithPath: output)
    if FileManager.default.fileExists(atPath: outURL.path) {
        try? FileManager.default.removeItem(at: outURL)
    }
    exit(1)
}

func parseMM(_ s: String) -> Double {
    Double(s.replacingOccurrences(of: "mm", with: "")) ?? 0
}