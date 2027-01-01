# Reference stylesheets

These JSON files are not bundled into the `bunchou` binary. Pass the directory with `--style-path`.

```bash
.build/release/bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf
```

A manuscript names a class with YAML `profile:`.

| `profile` | Role |
| --- | --- |
| `article-2col` | Two-column sample with the same body metrics as shipped `article` |
| `article-2col-tight` | Narrower two-column body, research front matter, submission-style bands (no folio) |
| `article-2col-tight-journal` | Same metrics as tight; twoside folio streams, `runningMark` |
| `article-2col-compact` | Compact two-column body |
| `letter` | US Letter paper and letter front matter |
| `article-sugaku` | One-column Sugaku theorem style |
| `article-1col-vertical` | One-column vertical block progression |

The engine ships only `article` (`Sources/BunchouCore/DocumentClasses/article.json`). That class is the default when `profile:` is omitted.
