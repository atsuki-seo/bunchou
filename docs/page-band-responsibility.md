# Page band responsibility

| Layer | Role |
| --- | --- |
| `Typesetter` page loop | `KihonFrame` from margins only; `#` updates `runningMarkLive`; `flushPage` snapshots `runningMarkForShipout`, folio ordinals, builds `PageBandFlushContext`, calls `PageBand.emit` |
| `PageStyle.swift` | `PageBandGeometry`, `PageBoxSet` / `PageBoxSetResolve`, `BandSource` (`manuscript` / `folio` / `runningMark` / `none`), anchors including `trim*` |
| `DocumentClassLoader` + class JSON | `pageStyle` → `PageBandGeometry`; forbidden legacy keys reject that stylesheet |
| `Parser` / `Manuscript` | `band-<slot>:` / `band-<slot>@<master>:` literals (static only; no `runningMark` in manuscript) |
| `FrontMatterLayout` | Title-block fields only (`article` preset); running mark defaults empty until first body `#` |
| `PDFWriter` | Per-page `MediaBox` / `TrimBox` / `BleedBox` from `LayoutResult.pageBoxes`; content translated by bleed inset |
| `PageBandTests` / `ParserTests` | Band literals, folio, running mark, spread masters, page-box anchors, forbidden keys |

Engine flow ([page-band-spec.md](page-band-spec.md)): `PageBand` resolves page master → merged `slots` → text from manuscript literals, `folio`, or `runningMark` in `PageBandFlushContext`. Page-box references consult `trim:` when choosing media vs trim extents.