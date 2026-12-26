import BunchouCore
import Foundation

// 論文の数値例に相当する小さな箱・糊・ペナルティ列。
// 走査した PDF には Grimm 段落の 601 項目の幅が揃っていないので、
// 論文が明示した値（字下げ 18、I=6、n=10、語間 6+3-2、o=9）で短い列を作る。
func paperExample() {
    var items: [BoxItem] = []
    items.append(BoxItem(kind: .box, width: 18))
    items.append(BoxItem(kind: .box, width: 6))
    items.append(BoxItem(kind: .box, width: 10))
    items.append(BoxItem(kind: .glue, width: 6, stretch: 3, shrink: 2))
    items.append(BoxItem(kind: .box, width: 9))
    items.append(BoxItem(kind: .glue, width: 0, stretch: 10000, shrink: 0))
    items.append(BoxItem(kind: .penalty, penalty: -Breaker.infinity))
    if let solved = Breaker.solve(items, lineWidth: 40) {
        print("paper-example breaks=\(solved.breaks.count) demerits=\(solved.demerits)")
        for b in solved.breaks {
            print("  line \(b.start)-\(b.end) ratio=\(b.ratio) demerits=\(b.demerits)")
        }
    } else {
        print("paper-example failed")
        exit(1)
    }
}

func parserExample() throws {
    let src = try String(contentsOfFile: "examples/case-c.txt", encoding: .utf8)
    let ms = try Parser.parse(src)
    print("parsed blocks=\(ms.blocks.count) footnotes=\(ms.footnotes.count) title=\(ms.title.title ?? "")")
}

paperExample()
try parserExample()
let args = Array(CommandLine.arguments.dropFirst())
if args.first == "216", args.count >= 2 {
    try Replay216.run(directory: args[1])
}
if args.first == "one", args.count >= 2 {
    try Replay216.debug(path: args[1])
}
