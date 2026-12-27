# Document class measurements

Units are PDF points. Character size is the body `Tf` em square. Leading is the median baseline delta on fill manuscripts.

```bash
python3 tools/gen_layout_fill.py --all
.build/release/bunchou examples/layout-fill-jp-journal-2col.txt -o /tmp/fill.pdf
python3 tools/measure_house.py --layout jp-journal-2col /tmp/fill.pdf
```

Expectations come from `measurement` in each JSON class file.

## Shipped classes (fill PDFs, 2026-12-27)

| Class | Size | Leading | Chars / line |
| --- | --- | --- | --- |
| jp-journal-2col | 9.57 | 14.88 | 24 |
| jp-conference-2col | 10.5 | 16.5 | 22 |
| jp-math-article | 10.5 | 16.5 | 43 |
| jp-physics-article | 9.0 | 14.8 | 25 |
| letter-article | 10.0 | 12.0 | 94 |

## Width prototype (journal class body)

| Margin keys | Chars / line |
| --- | --- |
| 20 mm sides, 7 mm gap | 24 |
| 16.5 mm sides, 8 mm gap (wider text block) | 25 |

## Heading level 1 (journal class)

`headingLevel1SizePt` 11.828 on fill PDF yields Tf 11.83 for `#` headings.