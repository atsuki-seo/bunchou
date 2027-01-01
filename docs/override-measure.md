# Author-override measurements

All PDF numbers are PDF points. Character size is the Tf em square. Ink height is the `pdftotext -bbox` height of a body line. Leading is the median baseline delta of consecutive body lines. Line gap is leading minus character size.

Reproduce a default house row with:

```bash
python3 tools/measure_house.py --layout article-2col-tight path/to/kana-journal.pdf
```

Reproduce an override row with:

```bash
python3 tools/measure_house.py --layout article-2col-tight --size 10.5 --leading 14.882 path/to/override.pdf
```

`--layout` also accepts `article`, `article-2col-compact`, and `article-2col`.

## Defaults before the override change

Fill manuscripts, current binary, inferred or explicit style.

| House | Size | Ink | Leading | Gap | Full line | Lines / column | Right edge | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Journal | 9.57 | 10.34 | 14.88 | 5.31 | 24 | 35 left | 538.58 | 20.00 mm |
| Sugaku | 10.50 | 11.34 | 16.50 | 6.00 | 43 | 18 | 524.41 | 25.00 mm |
| JPS | 9.00 | 9.72 | 14.80 | 5.80 | 25 | 30 left | 287.72 | 108.50 mm |
| Taikai | 10.50 | 11.34 | 16.50 | 6.00 | 22 | 30 left | 538.59 | 20.00 mm |

JPS fill did not fill the right column, so the recorded right edge is the left-column edge.

Journal fill hierarchy on the same PDF: heading Tf 11.01, abstract Tf 8.84, caption Tf 8.10 on `article-2col-tight-repr.pdf`.

## Override checks before the fix

Journal fill with `font-size: 10.5pt` still measured Tf 9.57 and leading 14.88. `--layout article-2col-tight --size 10.5 --leading 14.882` failed body-size and line-gap.

Journal fill with `line-height: 18pt` still measured leading 14.88. `--layout article-2col-tight --size 9.574 --leading 18` failed leading and line-gap.

A manuscript with an abstract and no `profile:` still wrote a PDF.

## Defaults after the fix

Fill manuscripts with explicit `profile:` and no override.

| House | Size | Ink | Leading | Gap | Full line | Lines / column | Right edge | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Journal | 9.57 | 10.34 | 14.88 | 5.31 | 24 | 35 left | 538.58 | 20.00 mm |
| Sugaku | 10.50 | 11.34 | 16.50 | 6.00 | 43 | 18 | 524.41 | 25.00 mm |
| JPS | 9.00 | 9.72 | 14.80 | 5.80 | 25 | 30 left | 287.72 | 108.50 mm |
| Taikai | 10.50 | 11.34 | 16.50 | 6.00 | 22 | 30 left | 538.59 | 20.00 mm |

These rows match the pre-change defaults.

## Overrides after the fix

Journal fill, measured values.

| Manuscript | Size | Ink | Leading | Gap | Full line | Lines / column | Heading Tf | Abstract Tf |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| no override | 9.57 | 10.34 | 14.88 | 5.31 | 24 | 35 left | 11.01 | 8.84 |
| `font-size: 10.5pt` | 10.50 | 11.34 | 14.88 | 4.38 | 22 | 35 left | 11.01 | 8.84 |
| `line-height: 18pt` | 9.57 | 10.34 | 18.00 | 8.43 | 24 | 28 left | 11.01 | 8.84 |
| both keys | 10.50 | 11.34 | 18.00 | 7.50 | 22 | 28 left | 11.01 | 8.84 |

`--layout article-2col-tight --size 10.5 --leading 14.882` passed on the size override. `--layout article-2col-tight --size 9.574 --leading 18` passed on the leading override.

On `journal-fill-lead.pdf`, left-column y 253.1 matches right-column y 253.1, and the next shared step is 18.0 pt. The two-column grid followed the new leading.

On `journal-lead.pdf`, display `(1)` to the next body line is 18.0 pt. The ruby line `かんじ` to the next body line is 18.0 pt.

`article-2col-tight-repr.pdf` still has caption Tf 8.10 and reference ink 9.55. A size override left those hierarchy sizes in place.

## Invalid values and collision after the later fix

- `font-size: huge`, `font-size: 10.5`, `font-size: 10.5mm`, `font-size: 0pt`, and `line-height: 0pt` exit 1.
- `font-size: 13.5pt` on journal leading 14.88 pt writes a PDF. Ink 14.58 pt.
- `font-size: 13.8pt` on journal leading 14.88 pt exits 1. Ink 14.904 pt.
- `line-height: 10.4pt` with journal body 9.57 pt writes a PDF. Ink 10.336 pt.
- `line-height: 10pt` with journal body 9.57 pt exits 1.
- A manuscript with an abstract and no `profile:` typesets with the default `article` margins and body tokens.

## Narrow columns and overfull

- `paper-sample.pdf` max x 529.73, margin 23.12 mm. No word crossed the 20 mm right margin.
- `article-2col-tight-repr.pdf` max x 531.41, margin 22.53 mm.
- `case-c.pdf` max x 461.40. The short sample does not fill the measure.
- `--layout` still records `right-edge` and does not hide a line that crosses the margin.
- JPS fill still ends at the left-column edge because the fill text does not enter the right column.
