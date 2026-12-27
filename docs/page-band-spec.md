# Page band specification

Page bands are static text painted in the margin strips outside the basic text frame (`KihonFrame`). They do not shrink or shift kihon. Placement judgments and legacy measure tables live in [page-band-judgment.md](page-band-judgment.md) and [page-furniture-measure.md](page-furniture-measure.md). Layer ownership is in [page-band-responsibility.md](page-band-responsibility.md).

## Retired surfaces

Manuscript `header:` / `footer:` and class `pageStyle.header` / `pageStyle.footer` are **rejected** on parse or stylesheet load. Use `band-<slot>:` and `pageStyle.slots` instead.

## Normative model

A LaTeX **page margin box**–style grid of six named slots, optional **conditional page masters** for parity and spread, kihon- and media-box **reference** anchors, and per-slot **folio** `source`.

### Named slots (closed catalog)

The slot catalog is **exactly six IDs**, fixed for manuscript keys, class JSON, and tests. It does not grow with parity, spread, or folio.

| Row | Slots |
| --- | --- |
| Top band | `top-left`, `top-center`, `top-right` |
| Bottom band | `bottom-left`, `bottom-center`, `bottom-right` |

**Parity and spread never add slot names.** Forbidden forever: `top-left-odd`, `bottom-right-verso`, `band-top-center-even:`, or any seventh slot id. Odd, even, recto, and verso are expressed only through **page masters** (`pageMasters`, `binding`, manuscript `band-<slot>@<master>:`), not by extending the slot enum.

Each slot is independent: class supplies geometry (base map plus optional per-master patches). Manuscript supplies at most one static literal per slot per master when `source` is `static`. Empty resolved text or missing geometry → nothing painted for that slot.

### Manuscript

Manuscript keys address **slot × master**, never slot×parity compound names (see closed catalog).

| Key | Active page master |
| --- | --- |
| `band-<slot>:` | `default` |
| `band-<slot>@<master>:` | `<master>` (see masters below) |

Example:

```text
band-top-center: 情報処理学会論文誌 Vol.65 No.12
band-bottom-left: 受付 2024年3月15日　採録 2024年8月1日
band-top-right@recto: （著者名は静的文字列のみ）
band-top-left@verso: （同上）
```

`<slot>` is one of the six slot names. `<master>` is one of: `default`, `first`, `odd`, `even`, `recto`, `verso`.

**Literal resolve** on each flushed page:

1. Determine the active master for that page (see below).
2. Use `band-<slot>@<active>:` if present, else `band-<slot>@default:`, else `band-<slot>:` (same as `@default`).
3. If merged slot `source` is `static`, paint the resolved literal when non-empty.
4. If merged slot `source` is `folio`, paint the engine folio string (see below). Manuscript literals for that slot are ignored.
5. If merged slot `source` is `none`, paint nothing.

Static literals: no interpolation or conditionals inside the string.

### Class JSON — slot geometry

`pageStyle.slots` is a map from slot name to margin context:

| Field | Role |
| --- | --- |
| `fontSizePt` | Band line size |
| `reference` | Vertical (and later horizontal) anchor; see **Reference anchors** |
| `offsetMM` | Offset from the chosen reference edge |
| `align` | `left` \| `center` \| `right` inside the slot’s horizontal span |
| `inset` | `{ "leftMM", "rightMM" }` (optional `insetLeftMM` / `insetRightMM` aliases on load) |
| `role` | Font role |
| `source` | `static` (default) \| `folio` \| `none`, or `{ "kind": "folio", … }` — see **Folio** |

Horizontal extent: `*-left`, `*-center`, `*-right` partition the kihon span (after shared insets) into three columns. The slot name picks the column; `align` fine-tunes within that column.

Defaults when `reference` is omitted: `marginTop` for `top-*`, `marginBottom` for `bottom-*`.

### Reference anchors

Bands always paint **outside** kihon and never change `KihonFrame` layout.

**Kihon-relative**

| `reference` | Anchor |
| --- | --- |
| `marginTop` | Kihon top edge (`frame.top`) |
| `marginBottom` | Kihon bottom edge (`frame.bottom`) |

**Media box** (`pageWidthPt` × `pageHeightPt` from the class / paper), origin bottom-left in the same coordinate system as typesetting.

| `reference` | Anchor |
| --- | --- |
| `pageTop` | Media top edge |
| `pageBottom` | Media bottom edge |
| `pageLeft` | Media left edge |
| `pageRight` | Media right edge |

`offsetMM` moves into the page from the anchored edge (positive = inward toward the sheet center). Page-box references exist so bands can sit in true top/bottom margin areas when kihon is not the desired vertical ruler; they still do not reserve band space inside kihon.

**Not implemented:** crop box, bleed box, or trim-gated anchor sets tied to `trim:`.

### Conditional page master

A **page master** selects which slot geometry overlay and which manuscript literals apply on a given page. Masters are a separate layer from slot naming.

**Class** `pageStyle.pageMasters` is a map of master name → `{ "slots": { ... } }`. Each entry’s `slots` is a **patch** deep-merged over `pageStyle.slots` for pages that resolve to that master. Omitted masters are not used unless referenced by resolution rules.

| Master | Typical use |
| --- | --- |
| `default` | Fallback when no more specific master matches |
| `first` | First body page (optional) |
| `odd` / `even` | Parity when not using spread masters |
| `recto` / `verso` | Spread faces when `pageStyle.binding` is `twoside` |

**`pageStyle.binding`**

| Value | Spread masters |
| --- | --- |
| `oneside` (default) | `recto` / `verso` are ignored; use `odd` / `even` if needed |
| `twoside` | Page 1 is `recto`; even indices `verso`, odd indices `recto` after page 1 |

**Resolution order** for each flushed page (first match wins):

1. `first` when the page is the first flushed body page and `pageMasters.first` exists.
2. If `binding` is `twoside`, `recto` or `verso` when `pageMasters` defines that key.
3. Else `odd` or `even` when defined.
4. `default` when defined.
5. Else implicit single master: base `pageStyle.slots` only, literals from `band-<slot>:`.

Manuscript overrides use `band-<slot>@<master>:` for the master chosen by this order, not by duplicating slot IDs.

**Parity without new slots (examples)**

| Goal | Mechanism |
| --- | --- |
| Different static text on recto vs verso | `band-top-right@recto:` and `band-top-left@verso:` on the same six slots |
| Folio only on recto | Base slot `source: folio`; `pageMasters.verso.slots.top-right.source: none` (or whichever slot carries folio) |
| Odd/even geometry tweak | `pageMasters.odd.slots` / `pageMasters.even.slots` patches only |

### Folio

Engine-driven **page number text** in a band slot. Distinct from body theorem labels and from **running heads** (still out of scope).

**Class only** — no manuscript `folio:` preamble. Per-slot:

```json
"top-right": {
  "source": { "kind": "folio", "scope": "body", "start": 1, "format": "arabic" },
  "fontSizePt": 8.5,
  "reference": "marginTop",
  "offsetMM": 4,
  "align": "right",
  "role": "jpSerif"
}
```

| `source.kind` | Meaning |
| --- | --- |
| `static` | Default; use manuscript literal resolve |
| `folio` | Format the current page index (see table below) |
| `none` | Never paint this slot on the active master |

| Folio field | Meaning |
| --- | --- |
| `scope` | `body` → number only pages flushed at or after body layout start; `sheet` → every flushed page including front matter |
| `start` | Integer shown on the first page that counts (default `1`) |
| `format` | `arabic` decimal string only in the first shipped folio subset |

Displayed value: `start + (ordinal − 1)` where `ordinal` is 1-based within `scope` over flushed pages. **Not in the first folio subset:** roman numerals, “page M of N”, reset on chapter, or front-matter roman + body arabic dual streams.

`Typesetter` already tracks a body page ordinal at `flushPage`; implementation passes the resolved folio value into `PageBand.emit` after master merge. Folio advances on every counting page even when a master sets `source: none` on that slot (the slot is blank, the counter still advances unless spec later adds `suppressCount`; default: counter always advances for counting pages).

**Legacy JSON:** top-level `pageStyle.folio` and other retired furniture keys stay **rejected** on load. Folio is only `slots.<name>.source.kind === "folio"`.

Submission styles omit folio slots entirely ([acceptance.md](acceptance.md)); final/journal classes may enable folio on a slot such as `top-right` per [page-furniture-measure.md](page-furniture-measure.md).

### What bands are not (scope)

These stay **out of scope** for page-band work. The engine does not implement them; class JSON keys that encoded the retired furniture model remain **forbidden** on load.

| Topic | Out of scope | Allowed alternative |
| --- | --- | --- |
| Running head | No automatic section titles, marks, or `runningHead` / `runningHeadSource` fields | Author types a fixed string in a slot literal (optionally per master) |
| Folio variants | No roman folios, no total-page (`of N`), no chapter resets, no legacy top-level `folio` key | `source.kind: folio` with `scope` / `start` / `format: arabic`, or static digits in a literal |
| Dynamic metadata | No `metadataLines`, no trim gates, no `when` on band content | Static literals per master or folio slot |
| Trim-dependent bands | Band text and band geometry ignore `trim:` | Paper size still follows `contract.finalTrim` |

Theorem / equation **running labels** in the body (`CompositionStyle`) are unrelated to page bands.

## Implementation status

| Piece | Spec | Engine |
| --- | --- | --- |
| Legacy `header:` / `footer:` | Retired | Removed |
| Six-slot grid + `pageStyle.slots` | This doc | Shipped |
| Conditional `pageMasters` + manuscript `@master` keys (no parity slot ids) | This doc | Shipped |
| Folio `source` on slots | This doc | Shipped |
| Page-box `reference` values | This doc | Shipped |
| Running head automation | Out of scope | Not planned |