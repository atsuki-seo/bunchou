# Block progression (writing direction)

Normative. Bunchou treats **block progression** (horizontal vs vertical composition) as an engine axis orthogonal to the text layout profile (`language:` → `western` | `jlreq` | `mixed`) and orthogonal to document-class JSON geometry tokens.

## Sources

| Topic | Normative source |
| --- | --- |
| Line breaking, kinsoku, emphasis | JIS X 4051:2004; [JLREQ](https://www.w3.org/TR/jlreq/) |
| Character orientation in vertical lines | Unicode [UAX #50](https://www.unicode.org/reports/tr50/) `Vertical_Orientation` |
| Upright glyph forms | OpenType `vert` (IVD/vrt2 where applicable) |
| Western letters in vertical text | JIS X 4051 §4.7 — rotate 90° clockwise |
| Two-digit numbers in vertical text | JIS X 4051 §4.8 — tate-chu-yoko (`text-combine-upright` analogue) |
| Binding | Vertical documents — **right binding** (first column at the trim right) |

Society-specific kerning or column counts live in profile JSON, not in Swift branches.

## Resolution

| Input | Field | Default |
| --- | --- | --- |
| Document class JSON | `blockProgression` | `horizontal` |
| Manuscript preamble | `block-progression:` | defers to class |

Accepted tokens: `horizontal`, `vertical` (`yoko`, `tate`, `tategaki`, `yokogaki` synonyms).

`language:` and `blockProgression` compose freely (e.g. `language: mixed` + `blockProgression: vertical`).

## Layout model

The engine reuses one breaker and kinsoku pipeline. Axes swap by progression:

| Concept | Horizontal | Vertical |
| --- | --- | --- |
| Inline progression | left → right | top → bottom |
| Line progression | top → bottom | right → left |
| Line measure (break width) | column width inside kihon | kihon height |
| Line pitch | `body.lineHeight` | `body.lineHeight` (column pitch) |
| Multi-column advance | next column left | next column leftward (toward trim left) |
| Page binding anchor | left edge | **right edge** |

Glyphs are emitted in trim coordinates. Rotated Latin uses `PlacedGlyph.rotationDeg` (clockwise degrees). Japanese punctuation and ideographs request `vert` shaping when the font provides glyphs.

## LayoutFlow

`LayoutFlow` holds progression-aware **line measure**, **column state** (vertical: right binding, columns advance toward trim left), and dispatches `placeLine` vs `placeLineVertical` through `LayoutLineDispatch`. Page breaks and `columnBreak` share the same column advance rules. Horizontal body layout continues to inline the equivalent state in `Typesetter.layout`; vertical uses `LayoutFlow` in `layoutVertical`.

## Embedded horizontal boxes

Display math, tables, listings, algorithms, figures (when horizontal), captions (JA/EN), and block kinds that are horizontal in the class profile are **embedded horizontal boxes**: the engine calls `EmbeddedHorizontalLayout.compose` → `HorizontalStripPlacer`, which reuses the same `Typesetter.placeLine`, `TableLayout`, and `paintMath` helpers as horizontal body layout (no second block-switch copy), then stamps the fragment into the vertical page.

| Box axis | Horizontal parent | Vertical parent |
| --- | --- | --- |
| Inline measure | column width | kihon width (horizontal box must fit the trim) |
| Block-axis consumption | line height × lines | fragment **width** toward trim left (`LayoutFlow.consumeBlockAxis`) |
| Inline-axis consumption | fragment height | fragment height along the column |

Figures and diagrams follow the same rule when their caption or content is horizontal.

## Front matter

When `frontMatter` is set on the class, `FrontMatterPlacer` paints the furniture sequence as a **horizontal box** at the trim top (margin-to-margin). Body columns begin at the returned Y; vertical columns do not compress kihon for bands or front matter.

## Page bands (vertical)

`PageBand.emit` receives `blockProgression`. Slot `reference` anchors and horizontal extent use the same kihon-relative margin strips as horizontal mode; kihon geometry is unchanged. Binding for folio masters follows class `pageStyle.binding` (right binding is a layout column anchor, not a band mirror). Manuscript `band-<slot>:` literals and folio streams behave identically.

### Block kinds in vertical reference

Heading and paragraph use vertical line placement. `table`, `displayMath`, `figure`, `listing`, `algorithm`, `theorem`, `list`, `references`, `acknowledgment`, and `appendix` use embedded horizontal layout. Endnotes follow the same placement policy as horizontal (`paragraph` | `document`).

## Authoring

| Construct | Syntax |
| --- | --- |
| Tate-chu-yoko | `〖…〗` around up to four digits or two-digit groups (JIS 4.8) |

Ruby, warichu, and `language:` behave as in horizontal mode; placement rotates with progression.

### Warichu and kenten (vertical lines)

| Construct | Horizontal inline axis | Vertical inline axis | Vertical line-progression offset |
| --- | --- | --- | --- |
| Warichu upper | above baseline (`+y`) | toward trim **right** (`+x` from column center) | — |
| Warichu lower | below baseline (`+y` lower row) | toward trim **left** (`−x`) | — |
| Warichu columns | left → right along the line | top → bottom (`cy` decreases) | — |
| Kenten (emphasis dot) | above glyph (`+y`) | **left** of glyph (`−x`), JLREQ side-dot analogue |

Warichu delimiters and breaker penalties are unchanged. Box widths along the line still come from `buildItems` (same as horizontal).

### Footnotes (vertical pages)

Footnote **marks** stay inline with body lines. Footnote **bodies** ship to the **kihon bottom strip**—the same physical edge as horizontal page-foot notes (JLREQ places vertical-layout notes at the page foot; Bunchou does not move them to the binding edge).

| Mechanism | Horizontal | Vertical |
| --- | --- | --- |
| Reserve | `colBottom()` lifts body floor by `12 pt × footnote count + 8 pt` | `colBottomLimit()` uses the same formula on **inline measure** (column height) |
| Shipout | Stack at `y = bottom + 8`, `x = first column left`, 12 pt leading | Same `y` stack from `kihon.bottom + 8`, `x = kihon.left`, `layout.noteSize` |
| Order | Manuscript footnote order reversed (bottom note nearest margin) | Identical |

Endnotes are unchanged (`paragraph` | `document`); only `ms.footnotes` uses the bottom strip.

### Overfull diagnostics

When a broken line’s natural width along **line measure** exceeds the column measure (after glue shrink is insufficient), the engine appends an `OverfullBox` (`kind: paragraph` for body lines, same slop constant as horizontal listing). Vertical records `width` as natural extent along the column, `measureMax` as allowed line measure, `x`/`y` at the line anchor (column center × `yTop`).

## Reference profiles

Horizontal reference profiles (`article-2col-tight`, `article-2col-compact`, `article-sugaku`, `article-2col`) stay horizontal.

Vertical acceptance uses `article-1col-vertical` and `examples/vertical-reference-repr.txt`. IPSJ “A4 縦型” in society guides means **portrait paper**, not vertical block progression.

## Verification

```bash
python3 tools/verify_vertical_profile.py --gate
```

**Layout oracle** (Swift `Typesetter.layout`, glyph geometry) proves progression mechanics that PDF extractors mishandle or omit: embedded horizontal boxes stamped so cell ink intersects `KihonFrame`, and page-band literals present in flushed layout glyphs. **Render oracle** (`pdftotext -bbox` / `measure_house.words_of`, plus content-stream checks where rotation applies) proves the same reference profile exposes table cell literals (`項目`, `progression`) and `band-bottom-center` text (`V-REF`) in the PDF text layer. Gates failing only on the render side indicate `PDFWriter` / ToUnicode / placement; failing only on layout indicate stamp or `HorizontalStripPlacer` geometry. Other gates cover Latin clockwise orientation, tate-chu-yoko span, rightmost column affinity on page 1, and unchanged horizontal platform exit-check.