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
6. If merged slot `source` is `runningMark`, paint the engine running mark string (class only; see **Running mark**).

**Interpolated literals** may use `{token}` placeholders (closed catalog, see **Band literal placeholders**). No conditionals inside the string.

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
| `source` | `static` (default) \| `folio` \| `runningMark` \| `none`, or `{ "kind": "folio" \| "runningMark", … }` — see **Folio** and **Running mark** |

Horizontal extent: `*-left`, `*-center`, `*-right` partition the kihon span (after shared insets) into three columns. The slot name picks the column; `align` fine-tunes within that column.

### Vertical block progression

When `blockProgression` is `vertical`, band slot `reference` anchors and horizontal thirds are unchanged: bands remain margin furniture outside `KihonFrame`. `PageBand.emit` accepts `blockProgression` for master merge only; kihon coordinates do not rotate with vertical columns.

Defaults when `reference` is omitted: `marginTop` for `top-*`, `marginBottom` for `bottom-*`.

### Reference anchors

Bands always paint **outside** kihon and never change `KihonFrame` layout.

**Kihon-relative**

| `reference` | Anchor |
| --- | --- |
| `marginTop` | Kihon top edge (`frame.top`) |
| `marginBottom` | Kihon bottom edge (`frame.bottom`) |

**Page box** edges come from `PageBoxSet` (class media size, contract trim sizes, default `3` mm bleed). Layout coordinates use the active **trim** size; PDF boxes are described under **PDF page boxes**.

| `reference` | Anchor |
| --- | --- |
| `pageTop` | Media top when `trim: submission`; trim top when `trim: final` |
| `pageBottom` | Media or trim bottom (same rule) |
| `pageLeft` | Media or trim left |
| `pageRight` | Media or trim right |
| `trimTop` | Trim top always |
| `trimBottom` | Trim bottom always |
| `trimLeft` | Trim left always |
| `trimRight` | Trim right always |

`offsetMM` moves into the page from the anchored edge (positive = inward toward the sheet center). Page-box references exist so bands can sit in true top/bottom margin areas when kihon is not the desired vertical ruler; they still do not reserve band space inside kihon.

**Not implemented:** crop box as a separate PDF box or anchor id.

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

Engine-driven **page number text** in a band slot. Distinct from body theorem labels and from band **running marks** ([Running mark](#running-mark) below).

**Class only** — no manuscript `folio:` preamble. Per-slot:

```json
"top-right": {
  "source": { "kind": "folio", "scope": "body", "streamId": "body", "start": 1, "format": "arabic" },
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
| `scope` | `body` → count only pages flushed after the first body block begins; `sheet` → every flushed page |
| `streamId` | Counter stream name (default: same string as `scope`). Multiple slots may share one stream; each stream advances independently per `scope` |
| `start` | Integer shown on the first page that counts for that stream (default `1`) |
| `format` | `arabic` (decimal) or `roman` (lowercase Roman) |

Displayed value: `start + (ordinal − 1)` where `ordinal` is 1-based for that `streamId` on counting pages. Counters advance on every counting page even when a master sets `source: none` on a folio slot (slot blank, counter still advances).

**Deferred (not implemented):** “page M of N” (total page count is unknown at single-pass `flushPage` shipout). Chapter folio reset on level-1 `#` is out of scope for this extension set.

Dual-stream example: `streamId: "front"` with `scope: sheet` and `format: roman` alongside `streamId: "body"` with `scope: body` and `format: arabic` (reference profile `article-2col-tight-journal`).

`Typesetter` already tracks a body page ordinal at `flushPage`; implementation passes the resolved folio value into `PageBand.emit` after master merge. Folio advances on every counting page even when a master sets `source: none` on that slot (the slot is blank, the counter still advances unless spec later adds `suppressCount`; default: counter always advances for counting pages).

**Legacy JSON:** top-level `pageStyle.folio` and other retired furniture keys stay **rejected** on load. Folio is only `slots.<name>.source.kind === "folio"`.

Submission styles omit folio slots entirely ([acceptance.md](acceptance.md)); final/journal classes may enable folio on a slot such as `top-right` per [page-furniture-measure.md](page-furniture-measure.md).

### Running mark

Automatic **section running text** in a band slot (class only). Distinct from manuscript literals and from body theorem labels.

```json
"top-right": {
  "source": "runningMark",
  "fontSizePt": 9,
  "reference": "marginTop",
  "offsetMM": 4,
  "align": "right"
}
```

| `source` | Meaning |
| --- | --- |
| `runningMark` | Paint the current running mark at page shipout |

Manuscript **`running-title:`** (YAML front matter): when non-empty after trim, that string is the running-mark source and level-1 `#` labels do not replace it. When omitted or empty, behaviour is unchanged (`runningMarkLive` updates on each level-1 `#`).

`Typesetter` keeps `runningMarkLive` and `runningMarkForShipout` (snapshot at each `flushPage`, TeX `\leftmark`-style one-page lag). Front matter pages ship an empty mark until the first body `#` has been seen (or until `running-title` is set at layout start).

### Band literal placeholders

Manuscript `band-<slot>:` / `band-<slot>@<master>:` values may reference title-block keys:

| Placeholder | YAML key |
| --- | --- |
| `{title}` | `title:` |
| `{volume}` | `volume:` |
| `{issue}` | `issue:` |
| `{received}` | `received:` |
| `{accepted}` | `accepted:` |

Unknown `{token}` names are a **parse error**. Missing key values substitute as empty at layout time.

### Slot visibility

Conditional band visibility uses **`pageMasters` only** (e.g. folio on recto via `pageMasters.verso` `source: none`). Profile-level `when` / `metadataLines` gates are not reintroduced.

Spread parity: use `pageMasters.recto` / `verso` to place `runningMark` on `top-right` vs `top-left` (see `running-mark-twoside-test` fixture).

**Legacy JSON:** `runningHead` / `runningHeadSource` stay **rejected**; use `source: runningMark` on slots.

### PDF page boxes

`PageBoxSet` on `LayoutResult`:

| Field | Source |
| --- | --- |
| Media | Class `pageWidthPt` × `pageHeightPt` |
| Trim | `contract.submissionTrim` or `contract.finalTrim` per `trim:` |
| Bleed | Default `3` mm beyond trim (`bleedMM`) |

`PDFWriter` emits `MediaBox`, `TrimBox`, and `BleedBox` per page. Trim content is laid out in trim coordinates; the content stream is offset by `bleedPt` so trim sits inside the expanded media. See [page-band-judgment.md](page-band-judgment.md) for anchor rules.

**Submission trim invariant (A4 journal profiles):** `pdfinfo -box` reports a larger `Page size` / `MediaBox` (media plus default 3 mm bleed). The `TrimBox` width and height must stay **595.28 × 841.89 pt** for IPSJ/JPS submission classes (`article-2col-tight`, `article-2col-compact`, …). Smoke and matrix row T1 check that trim extent, not the media line from `pdfinfo` without `-box`.

```bash
pdfinfo -box output.pdf | awk '/TrimBox/{print $3-$2, $4-$2}'
# expect 595.28 841.89 (within 0.06 pt)
```

`Typesetter` sets `LayoutResult.pageWidth` / `pageHeight` from `pageBoxes.trimWidthPt` / `trimHeightPt` so kihon geometry matches the same trim `PageBoxSet` ships to PDF.

### What bands are not (scope)

These stay **out of scope** for page-band work. The engine does not implement them; class JSON keys that encoded the retired furniture model remain **forbidden** on load.

| Topic | Out of scope | Allowed alternative |
| --- | --- | --- |
| Legacy running head JSON | No `runningHead` / `runningHeadSource` top-level keys | `source: runningMark` on slots, or static literals |
| Folio «M of N» | Not implemented (deferred; single-pass shipout) | `scope` / `streamId` / `format` per **Folio** |
| Chapter folio reset | Not implemented | Independent `streamId` streams |
| Legacy top-level `folio` key | Rejected on load | Per-slot `source.kind: folio` |
| Dynamic metadata | No `metadataLines`, no trim gates, no `when` on band content | Static literals per master or folio slot |
| Trim-blind page-box anchors | `page*` refs always use media on every trim mode | Use `trim:` / `trim*` refs per [page-band-judgment.md](page-band-judgment.md) |

Theorem / equation **running labels** in the body (`CompositionStyle`) are unrelated to page bands.

## Implementation status

| Piece | Spec | Engine |
| --- | --- | --- |
| Legacy `header:` / `footer:` | Retired | Removed |
| Six-slot grid + `pageStyle.slots` | This doc | Shipped |
| Conditional `pageMasters` + manuscript `@master` keys (no parity slot ids) | This doc | Shipped |
| Folio `source` on slots (`arabic` / `roman`, `streamId`) | This doc | Shipped |
| Band literal `{placeholder}` interpolation | This doc | Shipped |
| Manuscript `running-title:` | This doc | Shipped |
| Page-box `reference` values (media / trim) | This doc | Shipped |
| `runningMark` `source` | This doc | Shipped |
| `PageBoxSet` + PDF `TrimBox` / `BleedBox` | This doc | Shipped |