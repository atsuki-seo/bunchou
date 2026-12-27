# Document class measurements

Units are PDF points unless noted. Character size is the body `Tf` em square. Ink height is bbox height of a body line. Leading is the median baseline delta. Full line is the glyph count on the longest kana or Latin line.

Reproduce default house rows:

```bash
swift build -c release
python3 tools/gen_layout_fill.py --all
.build/release/bunchou examples/layout-fill-jp-journal-2col.txt -o /tmp/journal-fill.pdf
python3 tools/measure_house.py --layout jp-journal-2col /tmp/journal-fill.pdf
```

`measure_house.py` reads expected size, leading, gap, and chars from `Sources/BunchouCore/DocumentClasses/*.json`.

## Primary reference rows (prior read, 2026-12-27)

| Source | Size | Leading | Gap | Full line | Notes |
| --- | --- | --- | --- | --- | --- |
| jsample.pdf p.2 | 9.574 | 14.882 | 5.308 | 26 glyphs | IPSJ kit sample |
| ipsj.cls textwidth 177 mm, sep 8 mm | 9.574 | 14.882 | 5.308 | 25–26 | Class notation, not executed here |
| ipsjguide.pdf | 10.5 | — | — | sketch | Taikai sample page |
| sample.pdf (Sugaku) | 9.318 class | 16.300 | — | 45 `\Cwd` | A4 sketch PDF |
| Butsuri 79(12) p.2 | 9.0 | 14.80 | 5.80 | 26 | JPS published |
| bitcoin.org/bitcoin.pdf | 10.0 | 12.0 | 2.0 | long Latin | Letter reference |

## Bunchou five shipped classes (2026-12-27, after JSON load)

Fill manuscripts: `examples/layout-fill-*.txt`. Repr manuscripts: `examples/*-repr.txt`.

| Class | Size | Leading | Gap | Chars | Lines/col | Right margin mm |
| --- | --- | --- | --- | --- | --- | --- |
| jp-journal-2col | 9.57 | 14.88 | 5.31 | 24 | 37 | 20.00 |
| jp-conference-2col | 10.5 | 16.5 | 6.0 | 22 | 34 | 20.00 |
| jp-math-article | 10.5 | 16.5 | 6.0 | 43 | 34 | 25.00 |
| jp-physics-article | 9.0 | 14.8 | 5.8 | 25 | 38 | 20.00 |
| letter-article | 10.0 | 12.0 | 2.0 | 94 | 20 | 26.23 |

Repr PDF byte sizes unchanged after JSON migration (same sha256 as pre-migration rebuild on this machine).

## Journal column width fork (margin keys vs text width)

| Manuscript margins | Measured chars | Right margin mm |
| --- | --- | --- |
| 20/20 mm, gap 7 mm (guide keys) | 24 | 20.00 |
| 16.5/16.5 mm, gap 8 mm (177 mm class textwidth) | 25 | 16.50 |
| jsample.pdf reference | 26 | class layout |

## Heading level 1 (journal)

| Rule | Tf on journal fill PDF | Ink on section line |
| --- | --- | --- |
| Current `1.15 × body` | 11.01 pt | 11.89 pt (Bunchou repr) |
| jsample `16\JQ` | 11.828 pt | 11.34 pt ink on jsample (prior read) |
| jsample `16\Q` | 11.384 pt | alternate Tf in sample |

## Sixth class

```bash
.build/release/bunchou examples/whitepaper-excerpt.txt -o /tmp/whitepaper-excerpt.pdf
python3 tools/measure_house.py --layout en-whitepaper-letter /tmp/whitepaper-excerpt.pdf
```

Short excerpt passes body size and leading; char count is not a regression gate for that smoke file.