# Page band geometry (legacy page furniture retired)

Page furniture (running heads, folio counters, `metadataLines`, trim gates) is removed. Use manuscript `band-<slot>:` literals and class `pageStyle.slots`. Normative rules: [page-band-spec.md](page-band-spec.md). Kihon invariant: [page-band-judgment.md](page-band-judgment.md).

## IPSJ journal (`article-2col-tight`)

Sources: `ipsj.cls` Japanese proof mode (`\headsep9.5mm`, `\footskip11.7mm`), `HeadfontJ` = `12\JQ`.

| Slot | `fontSizePt` | `reference` | `offsetMM` | `align` | `role` |
| --- | --- | --- | --- | --- | --- |
| `top-center` | `12 × 0.7392507` ≈ 8.871 | `marginTop` | `9.5` | `center` | `jpSans` |
| `bottom-left` | body `referenceSize` ≈ 8.101 | `marginBottom` | `2` | `left` | `jpSerif` |

Example manuscript:

```text
band-top-center: 情報処理学会論文誌 Vol.65 No.12
band-bottom-left: 受付 2024年3月15日　採録 2024年8月1日
```

## `article` (`trim: final`)

Sources: `sugaku.cls` (`\headsep4mm`, `\nonbrefont` = `8.5\Jpt`, page number in header band).

| Slot | `fontSizePt` | `reference` | `offsetMM` | `align` |
| --- | --- | --- | --- | --- |
| `top-center` | `8.5` | `marginTop` | `4` | `center` |
| `top-right` | `13 × 0.71144` ≈ 9.249 | `marginTop` | `2` | `right` |

## Field reference

Each `pageStyle.slots.<name>` entry accepts `fontSizePt`, `reference`, `offsetMM`, `inset`, `align`, `role`, and optional `source`.

Forbidden in `pageStyle` (stylesheet load fails if present): `furniture`, `when`, `runningHeadSource`, `runningHead`, `folio`, `metadataLines`, `header`, `footer`.