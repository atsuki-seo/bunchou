# Page band responsibility

| Layer | Role |
| --- | --- |
| `Typesetter` page loop | `KihonFrame` from margins only; `flushPage` calls `PageBand.emit` with `bandLiterals` on every page |
| `PageStyle.swift` | `PageBandGeometry` (`slots`, optional `pageMasters`, `binding`) |
| `DocumentClassLoader` + class JSON | `pageStyle` → `PageBandGeometry`; forbidden legacy keys reject that stylesheet |
| `Parser` / `Manuscript` | `band-<slot>:` / `band-<slot>@<master>:` literals |
| `FrontMatterLayout` | Title-block fields only (`article` preset) |
| `ParserTests` | Band literals + geometry layout test |

Engine flow ([page-band-spec.md](page-band-spec.md)): `PageBand` resolves page master (six slot ids fixed; odd/even/recto/verso only as masters) → merged `slots` + manuscript literals or `source: folio` from `Typesetter` flush ordinals. Running heads stay out of scope.