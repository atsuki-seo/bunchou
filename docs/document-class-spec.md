# Document class specification

Bunchou document classes are JSON records under `Sources/BunchouCore/DocumentClasses/`. `StyleRegistry` loads every `*.json` at startup. Legacy society names map through `legacyAliases` in each file.

This spec was measured from primary sources named in the user task. Society `.cls` files were read as notation sources only. They were not executed. Earlier `docs/*` judgment files were opened after those readings.

## Fields every class carries

| Field | Meaning | Bunchou today |
| --- | --- | --- |
| `canonicalName` | Stable style id | `style:` key after resolve |
| `legacyAliases` | Old society names | `StyleRegistry.legacyAliases` |
| `paper` | Submission trim | `paper:` default |
| `pageWidthPt`, `pageHeightPt` | Media box | `PaperSize` when paper name is known |
| `defaultColumns` | Column count | `columns:` default |
| `margin*MM`, `columnGapMM` | Geometry from page edge | Manuscript margin keys |
| `body.*` | Type hierarchy body step | `Typesetter` body size and leading |
| `frontMatter` | Title block placer | `journal` / `conference` / `letter` |
| `heading` | Section numbering | `jpJournal`, `jpMath`, `decimalDot`, `none` |
| `theoremNumbering` | Theorem labels | `sequential` or `perSection` |
| `displayMathIndented` | Display equation x | Journal true, others false |
| `referenceBracket` | Bibliography mark | Journal `[n]`, others `n.` |
| `contract` | Future page furniture | Spec only. Not typeset this run |
| `measurement` | Expected layout probes | `measure_house.py --layout` |

### Contract block (not implemented)

These obligations are recorded for later work. No running head, folio, spanning table float, or B5 final trim is emitted now.

| Key | IPSJ journal | Taikai | Sugaku | JPS | Letter |
| --- | --- | --- | --- | --- | --- |
| `submissionTrim` | A4 | A4 | A4 (class B5 in source) | A4 horizontal | US Letter |
| `finalTrim` | B5 magazine | — | B5 | Magazine column | — |
| `runningHead` | jsample p.1 | forbidden | sample p.2 | published | bitcoin header style |
| `folio` | jsample | forbidden | sample | published | — |
| `spanningTableTop` | — | — | — | — | — |

Line-start prohibition and ruby stay in the Japanese engine (JLREQ / JIS X 4051). They are not class keys.

Author `font-size` and `line-height` overrides remain in the parser cascade after resolve. Values from the class apply when the manuscript omits those keys.

## Class tables (adopted values)

### `jp-journal-2col` (IPSJ Journal)

| Topic | Source | Adopted value |
| --- | --- | --- |
| Trim | jsample.pdf | A4 595.28×841.89 pt |
| Body size / leading | `13\JQ` / `21H` → jsample p.2 | 9.574 pt / 14.882 pt |
| Abstract | `12\JQ` / `18\h` | 8.838 pt / 12.756 pt leading |
| Caption / footnote step | `\footnotesize` | 8.101 pt |
| References | `\small` 15H | 8.838 pt |
| Columns | ipsj.cls | 2 |
| Margins (manuscript keys) | Guide + examples | 30/25/20/20 mm, gap 7 mm |
| Full-width line (measured) | Bunchou fill | 24 kana (jsample 26 glyphs) |
| Display math | jsample 4.4.2 | 1zw indent from column left |
| Float captions | jsample 4.5–4.6 | Figure below, table above |
| Heading numbers | jsample 4.3.1 | `1.` prefix |
| Front matter | Guide 2.8.1 | Journal placer |

### `jp-conference-2col` (IPSJ national convention)

| Topic | Source | Adopted value |
| --- | --- | --- |
| Trim / columns | 89th HTML | A4, 2 columns |
| Margins | 89th HTML | 30/25/20/20 mm, gap 7 mm |
| Body | ipsjguide.pdf body Tf | 10.5 pt / 16.5 pt |
| Folio | HTML | None on submission PDF |
| Front matter | ipsjguide.pdf | Conference placer |

### `jp-math-article` (MSJ Sugaku submission)

| Topic | Source | Adopted value |
| --- | --- | --- |
| Trim | sample.pdf on A4 | A4 one column |
| Body | Kept near sample 23H | 10.5 pt / 16.5 pt |
| Full line | sample box | 43 kana (reference 45 `\Cwd`) |
| Theorem numbering | sugaku-kitei II.2 | Per-section |
| Heading | sample / kitei | `1` + title, `定理 1.1` |
| Front matter | sample | Conference placer |

### `jp-physics-article` (JPS journal submission)

| Topic | Source | Adopted value |
| --- | --- | --- |
| Body | Butsuri 79(12) p.2 | 9.0 pt / 14.8 pt |
| Columns | toukou-kitei 2.1 | 2 on A4 |
| Full line | Published p.2 / kitei | 25 kana (guide 26) |
| Margins | examples | 25/25/20/20 mm, gap 7 mm |

### `letter-article` (Latin letter article)

| Topic | Source | Adopted value |
| --- | --- | --- |
| Trim | bitcoin.org/bitcoin.pdf | US Letter 612×792 pt |
| Body | bitcoin.pdf Latin | 10 pt / 12 pt |
| Heading | bitcoin.pdf | Decimal section numbers |
| Front matter | Letter layout | Letter placer |

### `en-whitepaper-letter` (sixth class, data-only smoke)

Same tokens as `letter-article`. Used to prove a new JSON file registers without Swift edits.

## Closed decisions (adopted)

| Topic | Adopted choice | Where recorded |
| --- | --- | --- |
| Author override of size and leading | Allow `font-size` and `line-height` after class defaults; hierarchy sizes stay society values | `Parser` + `policy.authorMayOverride` in JSON; `docs/override-contract.md` |
| Sugaku / JPS page style | Body metrics and numbering only, not independent page classes | `policy.sugakuJpsPageStyle` = `body-metrics-only` |
| Running head and folio on submission PDF | Do not emit on submission PDFs (taikai forbids folio; journal furniture waits for final trim) | `contract` + `policy.submissionFolio` / `submissionRunningHead` |
| Final trim vs submission A4 | Split `submissionTrim` and `finalTrim` in `contract`; only submission A4 is typeset | Per-class `contract` block |
| Class file location | Shipped JSON under `Sources/BunchouCore/DocumentClasses/` | `policy.classFiles` |
| Journal level-1 heading | `16\\JQ` = 11.828 pt, not `1.15 ×` body | `headingLevel1SizePt` on `jp-journal-2col` |
| Journal column width | Keep manuscript margin keys 20/20 mm and 7 mm gap | Default margins unchanged; 24 chars measured vs 26 on jsample |
| Journal front matter extras | `manuscript-type:` left of title; `affiliation-en:` after English authors | `Parser` + `placeJournalFront` |

## StyleBundle / Typesetter mapping

| StyleBundle / Typesetter | JSON field |
| --- | --- |
| `StyleBundle.body` | `body` |
| `bundle.frontMatter` | `frontMatter` |
| `bundle.heading` | `heading` |
| `bundle.theoremNumbering` | `theoremNumbering` |
| `bundle.displayMathIndented` | `displayMathIndented` |
| `bundle.referenceBracket` | `referenceBracket` |
| `setup.margin*` after resolve | margin*MM defaults |
| `headingLevel1SizePt` optional | Level-1 heading Tf; default `1.15 × body` when omitted |
| `LayoutOptions` title/author/mark | Still constants in `Typesetter` front placers |