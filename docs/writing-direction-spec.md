# Block progression (writing direction)

Block progression (`horizontal` or `vertical`) is orthogonal to `language:` and to document-class geometry.

## Sources

| Topic | Normative source |
| --- | --- |
| Line breaking, kinsoku, emphasis | JIS X 4051:2004; [JLREQ](https://www.w3.org/TR/jlreq/) |
| Character orientation in vertical lines | Unicode [UAX #50](https://www.unicode.org/reports/tr50/) `Vertical_Orientation` |
| Upright glyph forms | OpenType `vert` |
| Western letters in vertical text | JIS X 4051:2004 clause 4.7, rotate 90 degrees clockwise |
| Two-digit numbers in vertical text | JIS X 4051:2004 clause 4.8, tate-chu-yoko |
| Binding | Vertical documents use right binding |

## Resolution

| Input | Field | Default |
| --- | --- | --- |
| Document class JSON | `blockProgression` | `horizontal` |

YAML `block-progression:` is ignored. `language:` and class `blockProgression` compose, for example `language: mixed` with `blockProgression: vertical`.

## Axes

| Concept | Horizontal | Vertical |
| --- | --- | --- |
| Inline progression | left to right | top to bottom |
| Line progression | top to bottom | right to left |
| Line measure | column width | kihon height |
| Page binding anchor | left edge | right edge |

Heading and paragraph use the progression axes. Tables, display math, figures, listings, algorithms, theorems, lists, references, acknowledgments, and appendix use embedded horizontal layout on a vertical page.

## Authoring

Tate-chu-yoko is `〖…〗` around up to four digits.

Vertical acceptance uses `article-1col-vertical` and `examples/vertical-reference-repr.bch`. IPSJ “A4 縦型” means portrait paper, not vertical block progression.

```bash
python3 tools/verify_vertical_profile.py --gate
```
