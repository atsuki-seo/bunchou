# Composition operation specification

You are in the closed catalog of typesetting operations. The repository hub is [README.md](../README.md). Sibling indexes: [document class specification](document-class-spec.md), [page band specification](page-band-spec.md), [authoring grammar](authoring-grammar.md), [writing direction](writing-direction-spec.md).

Document-class JSON is a stylesheet. The engine owns the typesetting operations. A class cannot invent an operation the engine does not run. Society and publisher rules enter as parameter values on this catalog.

This catalog is **design**. The engine does not yet load `compositionOps`. Class JSON load rejects that key. Current behavior is in **Implementation status**.

## Closed catalog

Operation IDs are finite. Parity, recto and verso, `language`, `blockProgression`, and column count never add an ID. Those axes are parameters, page masters, or orthogonal manuscript and class fields.

Forbidden names include `inter-word-glue-western`, `widow-odd`, `keep-with-next-vertical`, `new-recto-twocol`, and any seventh page-master name such as `chapter`.

The class file must not carry TeX-macro freedom. Arbitrary penalty insertion, an arbitrary output routine, and an arbitrary front-matter step language are out of the catalog. Those surfaces would let a class create operations the engine does not own, and they would make unknown-key checks untestable.

Kinsoku character sets, ruby placement, and Knuth-Plass line solving stay in the engine. The class may pass numbers only.

Bunchou tokens are the normative IDs. TeX and CSS names appear in the alias lines under each layer.

### Line layer

Line breaking uses `Breaker.solve` (Knuth-Plass) on box, glue, and penalty items from `Typesetter.buildItems`.

| ID | Engine meaning | Class parameters | Manuscript | Default | Unknown value | `language` and `blockProgression` |
| --- | --- | --- | --- | --- | --- | --- |
| `inter-word-glue` | Western inter-word space is glue with width, stretch, and shrink | `widthEm`, `stretchEm`, `shrinkEm` | none | Target defaults `0.333`, `0.167`, `0.111`. Observed engine today uses a fixed space box | Reject | Apply on `western`, and on western runs in `mixed`. `jlreq` keeps the current space box. Same ID in vertical progression |
| `class-pair-glue` | JLREQ class-pair spacing from `Spacing.glue` | optional `stretchScale` only. The pair table stays in the engine | none | Current `Spacing` table. `stretchScale` `1` | Reject a rewritten pair table | Japanese classes. Progression swaps axes only |
| `kinsoku-penalty` | Line-start and line-end prohibition penalties | numeric penalty for finite cases such as small kana. The forbidden set stays in the engine | none | Infinity, or `150` for small kana | Reject a class-supplied character set | `jlreq` and Japanese runs in `mixed`. `western` keeps the current Western punctuation infinity |
| `hyphen-penalty` | Discretionary English hyphen penalty | `penalty`, `leftMin`, `rightMin` | none | `50`, `2`, `3`. Off when the profile is `jlreq` | Reject out-of-range numbers | Hyphenation on or off follows `language`. Same ID |
| `line-justify` | Distribute line glue to the measure | default align | `text-align` | `justify` | Reject as today | Same ID in both progressions |

Alias lookup: `inter-word-glue` is TeX inter-word glue. `kinsoku-penalty` is TeX penalty plus JLREQ kinsoku. `line-justify` is CSS `text-align` and TeX `\leftskip` fill.

### Page layer

Page and column advance today is greedy remaining measure (`Typesetter.ensure`, `ensureVertical`). Line breaks inside a paragraph stay Knuth-Plass.

The page layer uses CSS Fragmentation constraints on that greedy advance. Widow, orphan, keep, and forced breaks constrain `ensure`. Line solving stays in `Breaker`.

| ID | Engine meaning | Class parameters | Manuscript | Default | Unknown value | Axes |
| --- | --- | --- | --- | --- | --- | --- |
| `widow` | Minimum lines kept at the start of a fragment after a break | positive integer `lines` | none | `2`. Observed engine today allows `1` | Reject `0` or negative | Same ID at column end. No `widow-column` ID |
| `orphan` | Minimum lines kept at the end of a fragment before a break | positive integer `lines` | none | `2`. Observed engine today allows `1` | Reject `0` or negative | Same ID at column end |
| `keep-with-next` | Keep a heading with the following block in the same fragment | `headingLevels`, `lines` | none | Heading keep of `1` following line, matching the current `colBottom() + lineH` check | Reject an unknown level | Same ID in vertical progression |
| `keep-display` | Keep a display box unsplit, and keep the named neighbour lines with it | `beforeLines`, `afterLines`, `breakInside` | none | Unsplit box as today. Neighbour keep `0` | Reject | Vertical embedded boxes use the same ID |
| `break-inside` | Allow or forbid a break inside a block | `auto` or `avoid` | none | `avoid` for headings and display boxes | Reject | Same ID |
| `break-after` | Force or suppress a break after a block | class default | reserved manuscript key | `auto` | Reject | Values `auto`, `avoid`, `page`, `column` |

Alias lookup: `widow` and `orphan` are CSS `widows` and `orphans`, and TeX `\widowpenalty` and `\clubpenalty`. `keep-with-next` is CSS `break-after: avoid` on the heading. `break-inside` is CSS `break-inside`.

### Spread layer

Forced spread breaks use one ID, `break-before`, with a closed value set. Page masters stay the six names in [page-band-spec.md](page-band-spec.md). Masters paint bands. They do not move body start.

| ID | Engine meaning | Class parameters | Manuscript | Default | Unknown value | Axes |
| --- | --- | --- | --- | --- | --- | --- |
| `break-before` | Force or suppress a break before a block, including spread side | class default per block kind or heading level | reserved manuscript key | `auto`. Observed engine today never inserts a blank page | Reject | Values `auto`, `avoid`, `page`, `column`, `recto`, `verso`. `recto` and `verso` insert a blank page when needed. `binding` does not add IDs |
| `page-master` | Select band geometry and literals for the flushed page | existing `pageStyle.pageMasters` | `band-<slot>@<master>:` | Current resolve order in page-band-spec | Reject unknown master, as today | Furniture only |
| `front-matter-end` | Boundary between front matter and body | `break`: `none`, `page`, `recto`, or `verso` | none | `none`. Observed engine continues body on the same page | Reject | Same ID in vertical progression |

Alias lookup: `break-before` values `page`, `recto`, and `verso` match CSS Fragmentation and LaTeX `\clearpage`, `\cleardoublepage`, and `\openright`. `page-master` matches CSS named pages and `@page :left`, `:right`, and `:first`.

A chapter opening is `break-before: recto` on the chapter heading, plus an existing master such as `first` or `recto` for band furniture.

## Class injection

Class JSON may pass only parameters of IDs in this catalog. The designed field is `compositionOps`.

```json
"compositionOps": {
  "inter-word-glue": { "widthEm": 0.333, "stretchEm": 0.167, "shrinkEm": 0.111 },
  "widow": { "lines": 2 },
  "orphan": { "lines": 2 },
  "keep-with-next": { "headingLevels": [1, 2], "lines": 2 },
  "break-before": { "headingLevel1": "recto" }
}
```

Unknown keys in class JSON are rejected. Unknown `compositionOps` IDs are rejected. Unknown parameter values are rejected.

`language` stays a manuscript key. `blockProgression` stays a class field with a manuscript override. Neither field adds operation IDs.

### Presets

`FrontMatterLayouts` and `CompositionPresets` load from the engine bundle and from directories passed to `--style-path`, the same way class JSON loads. A `--style-path` directory may contain `FrontMatterLayouts/*.json` and `CompositionPresets/*.json`. Later paths override earlier ones.

A preset may only arrange existing front-matter step kinds (`plain`, `authorRow`, `wrapped`, `gap`) and existing `TitleBlock` keys. A preset cannot add a composition operation ID.

Unknown preset names are errors. An unknown front-matter `kind` is an error.

### Title block and headings

`TitleBlock` stays closed. Front-matter steps place existing keys only.

Manuscript headings stay `=` (level 1) and `==` (level 2). The class holds per-level size and `keep-with-next`. A `levels` array in a heading preset cannot add a third manuscript level.

## Acceptance writings

These four writings are catalog checks. They are not a request to implement one society rule in isolation.

Western inter-word glue uses `inter-word-glue` parameters only. The current engine cannot express this writing, because spaces are fixed boxes.

Widow and orphan control, plus heading keep, use `widow`, `orphan`, and `keep-with-next` only.

```json
"compositionOps": {
  "widow": { "lines": 2 },
  "orphan": { "lines": 2 },
  "keep-with-next": { "headingLevels": [1, 2], "lines": 2 }
}
```

A chapter opening uses `break-before` with value `recto`, plus existing `pageMasters`.

A society rule that a section heading must not sit alone at the bottom of a column uses `keep-with-next` with `lines` at least `1`. That writing needs a class parameter on an operation the catalog already names. It does not need a new ID.

A society rule that a chapter must open on recto needs `break-before: recto`. That value is already in the spread catalog. The current engine does not run it.

## Observation baseline

Observed with `.build/release/bunchou` at `b036ab43`. Probe manuscripts and class JSON lived under a temporary directory. The work tree was not modified. Those rows record that earlier engine. Current class JSON load is in **Implementation status**.

| Probe | Observation |
| --- | --- |
| English `text-align: justify` versus `left`, `language: western` | Inter-word gaps stayed about `3.5` pt on both. Line spans matched |
| Same English with `jlreq` and `mixed` | Gaps and breaks matched `western`. Hyphenation differed |
| Japanese justify versus left | Justified line width reached the article measure `453.54` pt. Left stayed `451.50` pt |
| `language: western` long words | Hyphen break `hydrochlor-` then `ofluorocarbons` |
| `language: jlreq` long words | No hyphen break |
| Widow probe | Page 2 started with a one-line remainder `november oscar papa.` |
| Orphan probe | Page 1 ended with the first line of the closing paragraph |
| Heading keep probe | Heading and following body moved together to the next page when remaining height was short |
| Display probe | Display moved as a unit. Preceding text could stay on the previous page |
| Two-side masters | `RECTO-MARK` and `VERSO-MARK` painted. Body still started immediately after front matter |
| Chapter heading on a four-page probe | Heading landed on page 4, a verso. No blank page |
| Unknown class top-level keys | Ignored. PDF written |
| Unknown `pageStyle` slot or master | Class dropped. CLI reported `未知の style` |
| Unknown `frontMatter` name | Empty steps. Title omitted |
| Unknown heading preset name | Fell through to `none` |
| `FrontMatterLayouts` beside `--style-path` | Ignored. Custom title omitted |
| `CompositionPresets` beside `--style-path` | Ignored. Headings unnumbered |
| YAML `dedication:` | Ignored |
| `===` heading | Parse error. Grammar allows only `=` and `==` |
| YAML `block-progression: vertical` | Stayed horizontal |

## Implementation status

| Piece | Spec | Engine |
| --- | --- | --- |
| Closed operation IDs in this catalog | This doc | Design only |
| `inter-word-glue` | This doc | Missing. Spaces are boxes |
| `class-pair-glue` | This doc | Shipped as `Spacing.glue`. Not class-parameterized |
| `kinsoku-penalty` | This doc | Shipped in `buildItems`. Not class-parameterized |
| `hyphen-penalty` | This doc | Shipped at penalty `50`. Not class-parameterized |
| `line-justify` | This doc | Shipped |
| Knuth-Plass line solve | Engine | Shipped in `Breaker.solve` |
| Greedy page and column advance | Engine | Shipped in `ensure` and `ensureVertical` |
| `widow` and `orphan` | This doc | Missing |
| `keep-with-next` | This doc | Coarse heading check only. Not class-parameterized |
| `keep-display` neighbour keep | This doc | Unsplit display box only |
| `break-before` values `page`, `recto`, and `verso` | This doc | Missing. Parser never emits `Block.columnBreak` |
| `page-master` | [page-band-spec.md](page-band-spec.md) | Shipped for bands |
| `front-matter-end` | This doc | Always `none` |
| Class JSON on `--style-path` | [document-class-spec.md](document-class-spec.md) | Shipped |
| Presets on `--style-path` | This doc | Missing. Bundle only |
| Reject unknown class keys | This doc | Load throws. Diagnostic names the file and the rejected key |
| Reject unknown preset names | This doc | Load throws. Diagnostic names the file and the rejected key |
| Heading levels `=` and `==` | [authoring-grammar.md](authoring-grammar.md) | Shipped |
| Per-level heading size | This doc | Level 1 only (`headingLevel1SizePt`) |

## Out of scope

ISO 690, SI enforcement, and other content rules stay out of this catalog. Manga, newspaper, and dictionary page models stay out of this catalog. Float placement stays in the existing `floats` class record.
