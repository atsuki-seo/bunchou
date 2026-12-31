# Bunchou authoring grammar (Design Alpha)

You are in the manuscript syntax reference. The repository hub is [README.md](../README.md). Sibling indexes: [examples](../examples/README.md), [style gallery](gallery/README.md), [example coverage matrix](example-coverage-matrix.md), [document class specification](document-class-spec.md), [developing notes](../DEVELOPING.md).

Normative surface for society manuscripts. Parse order and rule IDs: [docs/authoring-v2/precedence.md](authoring-v2/precedence.md). Migration from legacy flat preambles: `python3 tools/migrate_manuscript_v1_v2.py`.

## 1. File structure

```text
--- 
<YAML front matter>
---
<body>
```

- **Front matter:** YAML between `---` lines at byte 0.
- **Body:** UTF-8 lines after the closing `---`.

## 2. Front matter

| Key | Type | Required |
| --- | --- | --- |
| `profile` | string | yes for reference profiles |
| `title` | string | yes |
| `manuscript-type`, `title-en` | string | no |
| `authors` / `affiliations` | lists of objects | no |
| `abstract`, `abstract-en`, `keywords`, `keywords-en` | string or list | no |
| `author-en` | list of `{text, mark?}` | no |
| `font-size`, `line-height`, `text-align`, `heading-font-size` | pt / enum | override contract |
| `band-<slot>` | string | page-band literals |

Author: `{ name, mark?, affiliation-ref? }`. Affiliation: `{ id, name, mark? }`.

**Forbidden:** `paper`, `columns`, margin keys, `column-gap`, `style` (use `profile`).

## 3. Headings and back matter

| Mark | Level |
| --- | --- |
| `= ` | 1 |
| `== ` | 2 |

Profile `authoring.sectionAliases` map localized titles (e.g. `謝辞`) to acknowledgment / references / appendix collectors (rule B5), not generic headings.

## 4. Inlines

`$…$` and `\(...\)` math; `[n]` citations; `[@id]` xrefs; `[^id]` notes; ruby `｜base《reading》`; kenten `《《…》》`; warichu per profile.

## 5. Fenced blocks

| Kind | Role |
| --- | --- |
| `math` | display math (`label=` optional) |
| `bunchou-figure`, `bunchou-table`, theorem kinds, `bunchou-listing`, `bunchou-algorithm` | floats |
| `bunchou-align` | scoped `text-align` |

Pipe tables only inside `bunchou-table`. Root `|` lines are errors.

### Lists (Phase B8a–c)

Outside back-matter collectors, these line forms start a `Block.list` (not a paragraph):

| Kind | Line shape |
| --- | --- |
| Itemize | Trimmed line begins with `- `, `* `, or `+ ` |
| Enumerate | Trimmed line begins with `digits.` or `digits．` then space |
| Description | Non-empty term line, next trimmed line begins with `: ` |

Nested items indent two spaces per level. A blank line between items or between blocks inside an item makes the list **loose**; otherwise **tight**. After an item, a blank line and an indented paragraph (at least the item content column) continues that item. Japanese items use the JLREQ hanging indent and the same line-start prohibition as body paragraphs. Numbered lines under `== 参考文献` / profile references alias remain **references**, not enumerate lists.

## 6. Profile

`profile` resolves via `--style-path` JSON. Geometry and composition come from the profile unless an allowed override key is set.
