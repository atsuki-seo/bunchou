# Reference stylesheets

These JSON files are **not** bundled into the `bunchou` binary. They are examples of user-supplied document classes for regression manuscripts and measurement probes.

Load them when typesetting:

```bash
.build/release/bunchou examples/case-c.txt --style-path examples/styles -o output/case-c.pdf
```

| `style:` | Role |
| --- | --- |
| `article-2col` | Two-column sample with the same body metrics as shipped `article` |
| `article-2col-tight` | Narrower two-column body, research front matter, submission-style bands (no folio) |
| `article-2col-tight-journal` | Same metrics as tight; twoside folio streams (roman sheet / arabic body), `runningMark`, journal smoke in `examples/article-2col-tight-journal-smoke.bch` |
| `article-2col-compact` | Compact two-column body |
| `letter` | US Letter paper and letter front matter |
| `article-sugaku` | One-column Sugaku theorem style (reference profile) |

Shipped with the engine: only `article` (see `Sources/BunchouCore/DocumentClasses/article.json`), which is also the UA default when `style:` is omitted.