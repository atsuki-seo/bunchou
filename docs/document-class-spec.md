# Document class specification

You are in the document-class JSON reference. The repository hub is [README.md](../README.md). Sibling indexes: [examples](../examples/README.md), [style gallery](gallery/README.md), [example coverage matrix](example-coverage-matrix.md), [authoring grammar](authoring-grammar.md), [composition operations](composition-ops-spec.md), [developing notes](../DEVELOPING.md).

Document classes are JSON stylesheets. The engine ships one class, `article`, under `Sources/BunchouCore/DocumentClasses/`. That record is also the UA default when `style:` is omitted. Any other class is loaded from `--style-path` directories (later paths override earlier ones).

## Load rule

`DocumentClassLoader` is the load boundary. It parses each class JSON file into a `StyleBundle`. One schema table owns the allowed keys at every object path. Load walks the JSON, rejects unknown keys and unknown values of known keys, then builds the bundle.

Load fails closed. A rejected file throws. Catalog load used by parse and resolve throws the same error. The loader does not skip a bad file and continue. The diagnostic names the file and the rejected key. `未知の style` remains only when the catalog loaded and the requested `style:` name is absent.

Unknown keys, unknown preset IDs, unknown front matter names, unknown slot IDs, unknown master IDs, and unknown values of known keys all reject the file. Omitted optional keys keep the documented defaults. A present unknown value does not fall back.

`compositionOps` is not an allowed key until the engine reads it.

Shipped annotation keys that the engine does not read stay on the allowlist so measurement tools can keep reading them from class JSON: `measurement` and its nested probes, `policy.pageGeometry`, `contract.pageCountGuide`, `contract.printedPageGuide`, and `contract.spanningTableTop`.

The manuscript may name a class with `style:`. When it is omitted and neither `--style` nor `bunchou.toml` supplies one, the engine applies the UA default geometry and composition tokens of `article` without setting `style:` on the manuscript record. Unknown names still error at resolve.

Reference stylesheets for regression manuscripts live in `examples/styles/` (not bundled). See `examples/styles/README.md`.

## Record fields

| Field | Role |
| --- | --- |
| `canonicalName` | Value of `style:` after resolve |
| `paper` | Default `paper:` (`A4`, `Letter`, …) |
| `pageWidthPt`, `pageHeightPt` | PDF media box (pt). Layout trim width and height come from `contract.submissionTrim` / `contract.finalTrim` via `PageBoxSetResolve`, not from the manuscript `paper:` label. |
| `defaultColumns` | Default `columns:` |
| `margin*MM`, `columnGapMM` | Default margin keys |
| `body` | Body, caption, abstract, reference sizes (pt) |
| `frontMatter` / `frontMatterLayout` | Name of a layout preset under `FrontMatterLayouts/` (see below) |
| `composition` | Preferred injection for heading, theorem, reference list, and display math presets (see below) |
| `compositionOps` | Designed injection for closed typesetting operations. Catalog and current gaps: [composition-ops-spec.md](composition-ops-spec.md). Load rejects this key until the engine reads it |
| `heading` | Legacy preset name for heading numbering (defaults to `CompositionPresets/heading-*.json`) |
| `theoremNumbering` | Legacy preset name for theorem labels (`sequential` / `perSection`) |
| `displayMathIndented` | Legacy boolean mapped to `displayMath` preset when `composition` is omitted |
| `referenceBracket` | Legacy boolean mapped to `referenceList` preset when `composition` is omitted |
| `headingLevel1SizePt` | Optional level-1 `#` size; else `1.15 × body.fontSize` |
| `policy` | Documented author/runtime policy (not enforced by a separate engine) |
| `contract` | Final trim paper name |
| `pageStyle` | Optional `pageStyle.slots` (six ids), `pageMasters`, `binding`; manuscript `band-<slot>:` literals. `docs/page-band-spec.md`. Measure examples: `docs/page-furniture-measure.md` |
| `notes` | `endnote` (`idPrefix`, `markSymbol`, `placement`), optional `warichu` delimiters, optional `figure` diagram wrap |
| `floats` | Caption side and allowed float areas. See below |
| `tableCellPadEm` | Table cell padding as a fraction of table character size. See below |
| `measurement` | Expected probes for `measure_house.py --layout`. Allowed keys: `charsPerLineAtDefaultMargins`, `linesPerColumnAtDefaultMargins`, `referenceCharsPerLine`, `profile` |

### Floats

| Key | Role |
| --- | --- |
| `figureCaption` | `below` or `above`. Journal classes use `below`. |
| `tableCaption` | `below` or `above`. Journal classes use `above`. |
| `figurePlacement` | Default areas for a column figure: letters from `htbp`. |
| `tablePlacement` | Default areas for a column table. |
| `spanningPlacement` | Areas for a two-column span. IPSJ uses `t` (page top). |
| `figureAllowsHere` | When false, `h` is dropped even if the manuscript asks for it. IPSJ journal sets this false. |

Omitted `floats` uses the generic article defaults: figure captions below, table captions above, figures `htbp`, tables `tbp`, spans at the page top.

### Table cell padding

`tableCellPadEm` is the gap from the cell-content outer frame to the visible rule edge, in ems of the table character size. The engine default is `0.5`. A class may set `0.25` when space is tight. Values below `0.25`, including `0`, reject the class. Omitted `tableCellPadEm` uses `0.5`.

### Front matter presets

`frontMatter` names a JSON step list in `Sources/BunchouCore/FrontMatterLayouts/`. The engine runs those steps against title-block keys only. Loader maps legacy `researchArticle`, `research-article`, `journal`, and `conference` to `article`. The designed loader also reads `FrontMatterLayouts/` from `--style-path` directories ([composition-ops-spec.md](composition-ops-spec.md)).

| Preset | Typical use |
| --- | --- |
| `article` | Research layouts with abstract, keywords, and English title block |
| `letter` | Letter front matter |

### `heading`

| Value | Behaviour |
| --- | --- |
| `none` | No automatic section numbers |
| `decimalDot` | `1.` / `1.1` hierarchy |
| `sectionTheorem` | `1 導入` sections and `定理 1.1` style heads |

Loader accepts legacy `jpJournal` → `decimalDot`, `jpMath` → `sectionTheorem`.

### `composition`

| Key | Preset file prefix | Examples |
| --- | --- | --- |
| `heading` | `heading-` | `decimalDot`, `sectionTheorem`, `none` |
| `theorem` | `theorem-` | `sequential`, `perSection` |
| `referenceList` | `reference-` | `bracket`, `decimal` |
| `displayMath` | `display-math-` | `indentOneEm`, `center` |

Preset JSON lives under `Sources/BunchouCore/CompositionPresets/`. Templates use `{section}`, `{subsection}`, `{title}`, `{n}`, `{appendixLetter}`. The designed loader also reads `CompositionPresets/` from `--style-path` directories ([composition-ops-spec.md](composition-ops-spec.md)).

### Author overrides

After resolve, optional `font-size:` and `line-height:` (positive `pt`) override body size and leading. Hierarchy sizes stay class values.

### Manuscript front keys (all classes)

`manuscript-type:`, `affiliation-en:`, `band-<slot>:`, `band-<slot>@<master>:`, `running-title:`, `volume:`, `issue:`, `received:`, `accepted:`, and the existing title/author/abstract keys. Band literals may interpolate `{title}`, `{volume}`, `{issue}`, `{received}`, `{accepted}` (see `docs/page-band-spec.md`). Reference repr manuscripts live under `examples/`.

## Shipped class

| `style:` | Columns | Body (pt / pt leading) | Notes |
| --- | --- | --- | --- |
| `article` | 1 | 10.5 / 16.5 | UA default when `style:` is omitted; `sectionTheorem`, per-section theorems |

Add a class by dropping a new JSON file on a `--style-path` directory (or ship more files under `DocumentClasses/` when building a custom binary). Rebuild after changing bundled resources.

## Block progression (`blockProgression`)

Block progression (`horizontal`, `vertical`) selects layout axes (inline vs line direction, binding anchor). It is orthogonal to document-class geometry and to `language:`. Normative rules: `docs/writing-direction-spec.md`.

| Document class JSON | Manuscript override | Default |
| --- | --- | --- |
| `blockProgression` | `block-progression:` | `horizontal` |

Reference vertical acceptance: `article-1col-vertical` + `examples/vertical-reference-repr.txt`.

## Text layout profile (`language:`)

Text layout profile (`western`, `jlreq`, `mixed`) is resolved from the manuscript and is orthogonal to document-class JSON. Kinsoku, ruby placement, and Western line breaking stay in the engine only.

| Manuscript `language:` | Effective profile |
| --- | --- |
| `western`, `en`, `english`, `latin` | `western` |
| `jlreq`, `ja`, `japanese` | `jlreq` |
| `mixed`, `ja-en`, `bilingual` | `mixed` |
| *(omitted)* | `jlreq` |

`mixed` keeps per-character rules: JLREQ kinsoku on Japanese classes, Western word boundaries and optional hyphenation on Latin classes.

## Closed policies

| Topic | Choice |
| --- | --- |
| Omitted `style:` | UA default (`article` tokens); manuscript `style:` stays empty |
| Unknown `style:` | Error at resolve |
| Unknown class JSON key or value | Load throws. Diagnostic names the file and the rejected key. No PDF is written |
| Extra page styles | Geometry comes from the class record only |
| Page bands | Six slots; `pageMasters`; per-slot `source` (`folio`, `runningMark`, …); media/trim page-box anchors; PDF page boxes; kihon unchanged. `docs/page-band-spec.md` |
| Final trim | `contract.finalTrim` switches paper when `trim: final` |

Japanese line-start prohibition and ruby stay in the layout engine, not in the class file. Closed line, page, and spread operations are in [composition-ops-spec.md](composition-ops-spec.md).