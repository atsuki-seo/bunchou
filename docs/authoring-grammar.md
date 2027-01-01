# Bunchou authoring grammar

You are in the manuscript syntax reference. The repository hub is [README.md](../README.md). Sibling indexes: [examples](../examples/README.md), [style gallery](gallery/README.md), [example coverage matrix](example-coverage-matrix.md), [document class specification](document-class-spec.md), [developing notes](../DEVELOPING.md).

A manuscript starts with YAML front matter. Convert a flat `key: value` preamble with `python3 tools/migrate_flat_manuscript.py`.

## File structure

```text
---
<YAML front matter>
---
<body>
```

The first line is `---`. A file that does not start with `---` is rejected.

## Front matter

| Key | Type | Required |
| --- | --- | --- |
| `profile` | string | no. Omitted `profile:` uses bundled `article` unless `--style` or `bunchou.toml` names a class |
| `title` | string | no |
| `language` | string | no. Default `jlreq` |
| `manuscript-type`, `title-en` | string | no |
| `authors` / `affiliations` | lists of objects | no |
| `abstract`, `abstract-en`, `keywords`, `keywords-en` | string or list | no |
| `author-en` | list of `{text, mark?}` | no |
| `font-size`, `line-height`, `text-align`, `heading-font-size` | pt / enum | override contract |
| `band-<slot>` | string | page-band literals |
| `trim` | `submission` or `final` | no |

Author: `{ name, mark?, affiliation-ref? }`. Affiliation: `{ id, name, mark? }`.

`language:` tokens: `western` / `en` / `english` / `latin`; `jlreq` / `ja` / `japanese`; `mixed` / `ja-en` / `bilingual`.

**Forbidden:** `paper`, `columns`, margin keys, `column-gap`, `style`. Use `profile:` for the class. Paper, columns, and margins come from the class JSON, or from CLI `--columns` and `--margin-*`.

YAML `block-progression:` is ignored. Vertical pages come from class JSON `blockProgression`.

Unknown YAML keys are ignored.

## Headings and back matter

| Mark | Level |
| --- | --- |
| `= ` | 1 |
| `== ` | 2 |

A line that starts with `===` is a parse error.

`== 謝辞`, `== 参考文献`, `== 付録`, and the matching English titles, plus class `sectionAliases`, start acknowledgment, references, or appendix collectors.

## Inlines

`$…$` and `\(...\)` math; `[n]` citations; `[@id]` xrefs; `[^id]` notes; ruby `｜base《reading》`; kenten `《《…》》`; warichu per profile; tate-chu-yoko `〖…〗`.

`[n]` must match a references entry. `[@id]` must match a registered label. Duplicate labels are errors.

## Fenced blocks

| Kind | Role |
| --- | --- |
| `math` | display math (`label=` optional). Every display math block is numbered |
| `bunchou-figure`, `figure` | figures |
| `bunchou-table`, `table` | tables |
| `bunchou-theorem`, `theorem`, `lemma`, `definition`, `proof` | theorem-like blocks |
| `bunchou-listing`, `listing` | listings |
| `bunchou-algorithm`, `algorithm` | algorithms |
| `bunchou-align`, `align` | scoped `text-align` |

An unknown fence info string is a parse error.

Figure fences accept `path`, `picture`, `uml`, `diagram` / `source`, `caption`, `caption-en`, `id`, `span`, `width`, `height`, `aspect`, and `placement`. A figure needs one of `path`, `picture`, `uml`, `diagram` / `source`, or reserved `mermaid`. Pipe tables belong only inside a table fence. A root `|` line is an error.

## Lists

| Kind | Line shape |
| --- | --- |
| Itemize | Trimmed line begins with `- `, `* `, or `+ ` |
| Enumerate | Trimmed line begins with `digits.` or `digits．` then space |
| Description | Non-empty term line, next trimmed line begins with `: ` |

Nested items indent two spaces per level. Numbered lines under a references collector stay references.

## Profile

`profile` resolves through `--style-path` JSON, then CLI `--style`, then `bunchou.toml` `default_style`, then bundled `article`. A manuscript `profile:` wins over `--style`.
