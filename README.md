# Bunchou

Swift の横組組版システム。原稿を渡すと PDF を出す。

```bash
swift build -c release
.build/release/bunchou examples/case-c.txt -o output/case-c.pdf
```

判断（`BunchouCore`）と PDF 書き出し（`BunchouPDF`）は分けてある。判断部分は PDF に依存しない。

横組。ルビ、圏点、見出し、脚注、表、学会の表題部、図、数式、参考文献を扱う。柱、ノンブル、後注、割注、表のページ分割は入れていない。

```bash
.build/release/bunchou examples/with-extras.txt -o output/with-extras.pdf
```
