# Design Alpha parsing precedence

Normative for implementers. Modeled on [CommonMark phase 1 / phase 2](https://spec.commonmark.org/0.31.2/#appendix-a-parsing-strategy): **block structure first**, then **inline structure** inside paragraphs and other text-bearing leaves.

`Parser.parse` accepts a manuscript whose first bytes are `---`. The rule IDs below are the current contract.

## Phase P0 — Front matter (bytes before body)

| ID | Condition | Action |
| --- | --- | --- |
| P0.1 | First line is `---` | Enter YAML mode until a closing `---` on its own line (trimmed). |
| P0.2 | YAML parse | Populate `TitleBlock`, `PageSetup` overrides, `bandLiterals`, `profile` → `setup.style`. **Reject** `paper`, `columns`, `margin-*`, `column-gap`, and `style`. |
| P0.3 | No `---` at byte 0 | **Error**. The manuscript must start with YAML front matter. |
| P0.4 | After front matter | Line pointer at first body line; `notesPolicy` from resolved profile bundle when `profile` set. |

## Phase B — Block structure (body lines, sequential)

Process each line with leading spaces **preserved for paragraph join**, block probes use **trimmed** line `t` unless noted.

| ID | Condition (first match wins) | Action |
| --- | --- | --- |
| B1 | `t` is empty | Flush paragraph buffer; clear pending paragraph directives. |
| B2 | `key: value` matches `blockDirective` (`text-align`, `heading-font-size`, …) | Set pending directive; **do not** flush. |
| B3 | `t` matches `[^id]:` footnote definition | Flush para; append `Footnote` / `Endnote`; advance. |
| B4 | Opening fenced code: `` ``` `` at column ≤3, matching CommonMark fence run | See **Fence sub-rules**; flush para first. |
| B5 | **Back-matter alias** (see `back-matter.md`): `t` is `== ` + title in profile `authoring.sectionAliases` | Flush para; enter ack / references / appendix collector; advance. |
| B6 | `t` has prefix `== ` (and B5 did not match) | Flush para; `Block.heading(level: 2, …)`; advance. |
| B7 | `t` has prefix `= ` (single `=`, not part of `==`) | Flush para; `Block.heading(level: 1, …)`; advance. |
| B7a | `t` has prefix `===` | **Error**. Grammar allows only `=` and `==`. |
| B8 | `t` has prefix `\|` | **Error** at document root. Tables belong only inside a `bunchou-table` fence. |
| B8a | `t` matches `^[-*+] ` (nested items: +2 spaces per level) | Flush para; parse `Block.list` (`itemize`); advance past list. |
| B8b | `t` matches `^\d+[\.．] ` (same indent rule) | Flush para; parse `Block.list` (`enumerate`); advance. Not used inside the references collector. |
| B8c | Term line + following `t` starting with `: ` | Flush para; parse `Block.list` (`description`); advance. |
| B9 | Else | Append **raw** line (with original leading spaces) to paragraph buffer; advance. |
| B10 | End of input | Flush paragraph buffer. |

### Fence sub-rules (B4)

| ID | Condition | Action |
| --- | --- | --- |
| B4.1 | Info string matches `math` (+ optional `label=id`) | Collect lines until closing `` ``` ``; `Block.displayMath` with label. |
| B4.2 | Info string matches `bunchou-figure`, `bunchou-table`, `bunchou-theorem`, `bunchou-lemma`, `bunchou-definition`, `bunchou-proof`, `bunchou-listing`, `bunchou-algorithm` | Collect until close; parse body per float kind (KV header + tail). Figure keys are `path`, `picture`, `uml`, `diagram` / `source`, reserved `mermaid`, `caption`, `caption-en`, `id` / `label`, `span` / `columns`, `width`, `height`, `aspect`, and `placement` / `place`. Other `key: value` lines stay in the figure body so UML compartments and timing events keep their colons. |
| B4.3 | Unknown info string | **Error**. |
| B4.4 | Closing fence | Line that is only `` ``` `` (trimmed), with fence length ≥ opener. |

Inside `bunchou-table` body only:

| ID | Condition | Action |
| --- | --- | --- |
| T1 | Trimmed line starts with `\|` | Table row (GFM); **no** phase B re-entry. |
| T2 | Other non-empty lines before rows | KV header (`id:`, `caption:`). |

### Ack / references collector (B5)

| ID | Condition | Action |
| --- | --- | --- |
| K1 | Blank line after content started | End collector. |
| K2 | Line would match B3–B7 at trim | End collector; re-process line. |
| K3 | Else | `parseInlines` → append to ack paras or reference entries (strip `^\d+[\.．]\s*` for refs). |

## Phase I — Inline structure (`parseInlines`, left-to-right)

Applied to paragraph text, heading titles, theorem bodies, captions, table cells, reference lines.

| ID | Condition at `i` | Action |
| --- | --- | --- |
| I1 | `《《` | Kenten span until `》》`. |
| I2 | `$` | Math until next `$`; `Inline.math`. |
| I3 | `[` + `@` | Xref until `]`; `Inline.xref`. |
| I4 | `[` + digits + `]` | Citation; `Inline.citation`. |
| I5 | `[^` … `]` | Note mark. |
| I6 | Warichu open delimiter (profile) | Warichu. |
| I7 | `｜` before `《` | Explicit ruby. |
| I8 | `《` (after kanji backscan for base) | Ruby. |
| I9 | Else | Literal text run. |

**Block beats inline:** No phase I on lines already consumed as B4/T1/K fences.

## Flat manuscripts

`Parser.parse` rejects a file that does not start with `---`. Convert a flat `key: value` preamble with `python3 tools/migrate_flat_manuscript.py`. Display math uses a `math` fence. Back matter uses `==` plus a profile alias. A root `|` table line is an error.
