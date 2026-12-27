# Page furniture defaults

Offsets are relative to the basic text frame (kihon): margin box edges in the Typesetter, not the page edge.

## IPSJ journal (`jp-journal-2col`, `trim: final`)

Sources: `output/verify-proof/.../ipsj.cls` Japanese proof mode (`\headsep9.5mm`, `\footskip11.7mm`), `HeadfontJ` = `12\JQ`, `botnomble` = `13\Q`. `\JQ=0.7392507pt`, `\Q=0.71144pt`.

| Piece | Field | Default |
| --- | --- | --- |
| Running head | `fontSizePt` | `12 × 0.7392507` ≈ 8.871 |
| Running head | `reference` | `kihonTop` |
| Running head | `offsetMM` | `9.5` (class `headsep`) |
| Running head | `align` | `center` |
| Folio | `fontSizePt` | `13 × 0.71144` ≈ 9.249 |
| Folio | `reference` | `kihonBottom` |
| Folio | `offsetMM` | `-13` (page number ≈ 12 mm from physical bottom with 25 mm kihon bottom margin) |
| Folio | `align` | `center` |

### Article metadata (`pageStyle.metadataLines`, `trim: final`, first body page)

Sources: same `ipsj.cls` header band as running head (`\headsep9.5mm`, `HeadfontJ`); received/accepted in `\small` above footer page number (`\footskip` band).

| Piece | `format` fields | `reference` | `offsetMM` | `fontSizePt` |
| --- | --- | --- | --- | --- |
| Journal banner | `volume`, `issue` | `kihonTop` | `9.5` (same as running head) | `12 × 0.7392507` ≈ 8.871 |
| Received / accepted | `receivedDate`, `acceptedDate` | `kihonBottom` | `2` (inside kihon, above folio) | body `referenceSize` ≈ 8.101 |
| Folio | — | `kihonBottom` | `-13` | `13 × 0.71144` ≈ 9.249 |

## Sugaku / `jp-math-article` (`trim: final`)

Sources: `sugaku.cls` (`\headsep4mm`, `\footskip6mm`, `\nonbrefont` = `8.5\Jpt`, page number in `@oddhead` outer corner).

| Piece | Field | Default |
| --- | --- | --- |
| Running head | `fontSizePt` | `8.5` |
| Running head | `reference` | `kihonTop` |
| Running head | `offsetMM` | `4` (`headsep`) |
| Running head | `align` | `center` (`\rightmark` / `\leftmark`) |
| Folio | `fontSizePt` | `13 × 0.71144` ≈ 9.249 |
| Folio | `reference` | `kihonTop` |
| Folio | `offsetMM` | `2` (header band above kihon top) |
| Folio | `align` | `right` (odd-page outer corner in class) |

## Overrides

Class JSON `pageStyle.runningHead` and `pageStyle.folio` accept `reference`, `offsetMM`, `fontSizePt`, `insetLeftMM`, `insetRightMM`, `align`. Legacy `offsetTopMM` / `offsetBottomMM` map to `kihonTop` / `kihonBottom` respectively.

`pageStyle.when` is `final` (default), `submission`, or `always`. `runningHeadSource` is `headingMarkOnPage` (default) or `persistentHeading`.