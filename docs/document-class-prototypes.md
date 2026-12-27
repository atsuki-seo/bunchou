# Document class prototypes

Throwaway comparisons for branches that measurement can rank. PDFs land under `/tmp/bunchou-verify-dc/` when reproduced from `examples/layout-fill-*.txt`.

## Journal body size (already adopted)

| Variant | Size | Leading | Full line | Verdict |
| --- | --- | --- | --- | --- |
| Keep 10.5 / 16.5 | 10.5 | 16.5 | 22 | Discarded |
| jsample 9.574 / 14.882 | 9.574 | 14.882 | 24 on margin keys | **Adopted** |

See `docs/kihon-hanmen-prototypes.md` for the earlier run.

## Journal column width: margin keys vs class textwidth

Measured 2026-12-27 on kana fill lines at the adopted body size.

| Layout rule | margin L/R | column gap | Chars per line | vs jsample 26 |
| --- | --- | --- | --- | --- |
| Manuscript guide keys | 20 mm | 7 mm | 24 | −2 |
| Class `\textwidth` 177 mm + sep 8 mm | 16.5 mm | 8 mm | 25 | −1 |

**Recommendation:** Keep margin keys as the default manuscript contract. Authors already set `margin-*` and `column-gap` in examples. Moving to 177 mm textwidth requires recomputing symmetric margins and still misses 26 glyphs on full kana lines with Noto. Closing the last glyph likely needs punctuation width or font metrics match to the kit, not margin tweaks alone.

## Journal heading level 1: `1.15 × body` vs sample `16\JQ`

| Rule | Computed Tf | Measured on Bunchou fill |
| --- | --- | --- |
| `1.15 × 9.574` | 11.01 pt | Tf 11.01 on `# 見出し` |
| `16 × 0.7392507` (`\JQ`) | 11.828 pt | jsample section Tf (prior read) |
| `16 × 0.71144` (`\Q`) | 11.384 pt | secondary Tf in jsample |

**Adopted:** `headingLevel1SizePt` 11.828 pt on `jp-journal-2col`. Other classes omit the field and keep `1.15 × body`.

## Sixth class without Swift

1. Add `Sources/BunchouCore/DocumentClasses/en-whitepaper-letter.json`.
2. Rebuild `bunchou` (resource bundle picks up the file).
3. Typeset `examples/whitepaper-excerpt.txt`.

No `StyleRegistry` edit is required.

## Discarded branches (unchanged)

- Sugaku body 9.318 pt on A4 (48 chars per line).
- Taikai 21H leading with 10.5 pt body.
- Caption/abstract ratios 0.90 / 0.95 of an obsolete 10.5 pt journal body.