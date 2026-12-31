# Bunchou authoring grammar (Design Alpha)

You are in the manuscript syntax reference. The repository hub is [README.md](../README.md). Sibling indexes: [examples](../examples/README.md), [style gallery](gallery/README.md), [example coverage matrix](example-coverage-matrix.md), [document class specification](document-class-spec.md), [developing notes](../DEVELOPING.md).

Normative surface for society manuscripts. Parse order and rule IDs: [docs/authoring/precedence.md](authoring/precedence.md). Convert a flat `key: value` preamble with `python3 tools/migrate_flat_manuscript.py`.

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

A line that starts with `===` is a parse error. The grammar allows only `=` and `==`.

Profile `authoring.sectionAliases` map localized titles (e.g. `謝辞`) to acknowledgment / references / appendix collectors (rule B5), not generic headings.

## 4. Inlines

`$…$` and `\(...\)` math; `[n]` citations; `[@id]` xrefs; `[^id]` notes; ruby `｜base《reading》`; kenten `《《…》》`; warichu per profile.

`[n]` must match a references entry. `[0]` and `n` greater than the reference count are errors. `[@id]` must match a registered label. Duplicate labels are errors.

## 5. Fenced blocks

| Kind | Role |
| --- | --- |
| `math` | display math (`label=` optional). Every display math block is numbered, including blocks without `label=` |
| `bunchou-figure`, `bunchou-table`, theorem kinds, `bunchou-listing`, `bunchou-algorithm` | floats |

An unknown fence info string is a parse error.

Figure fences accept `path`, `picture`, `uml`, `diagram` / `source`, `caption`, `caption-en`, `id`, `span`, `width`, `height`, `aspect`, and `placement`. A figure needs `path`, `picture`, `uml`, `diagram` / `source`, or reserved `mermaid`. A raster `path` that is missing or does not resolve is an error. `uml` is a native UML figure; the first body line names the kind (`class`, `sequence`, `state`, …). UML body lines such as `+id: String` or `0: low` stay in the diagram source. Shared diagram IR and the reserved `mermaid` field are in [diagram-scope.md](diagram-scope.md). `width` is a length (`40mm`, `80pt`), `columnwidth`, or `textwidth`. `height` is a length. `aspect` is height divided by width. `placement` is a subset of `htbp`. The class `floats` record can drop `h`. An omitted `width` keeps the PDF or drawing natural size and shrinks it to the column or text width when it would overflow. Table fences accept `placement` with the same letters. Listing and algorithm fences accept optional `id:` / `label:`. Printed listing captions stay unnumbered. Algorithm cross-references use the printed `Alg. n` form. Listing cross-references use `リストn`.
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
