# Bunchou verification map

User-facing behavior is **typesetting manuscripts to PDF** plus the quality checks exercised in README. Read this index before a proof, then open the feature file for the recipe.

## Baseline preconditions

- `bunchou-verify-ctl doctor` exits `0`.
- Release binary available (`.build/release/bunchou`) after `bunchou-verify-ctl build`.
- Japanese fonts present under `fonts/`.
- Fresh `RUN_ID`; scratch work under `/tmp/bunchou-verify-$RUN_ID/`.
- Proof artifacts under `output/verify-proof/$RUN_ID/` (gitignored but durable on disk).

## Driving conventions

- One `bunchou` invocation per typeset step unless the feature says otherwise.
- Prefer manuscripts in `examples/` named by the feature file.
- Run `verify_paper.py` for semantic PDF content; run `observe_paper.py` for geometry and CID checks.
- Record which feature ID and manuscript path each artifact used.

## Proof and skip reporting

- Include stdout/stderr and exit codes for every command.
- For observe proofs, keep `observe.json` and rendered PNGs.
- If a pinned font is missing from `fonts/`, report failure from `bunchou` stderr; do not mark the feature verified.

## Feature entry contract

Each feature file has H1, one summary paragraph, then H2 sections: `Sub-features`, `How to get to it (user POV)`, `Driving it with bunchou-verify-ctl`, `Gotchas`.

## Features

- [Journal paper sample](./paper-journal-sample.md) — `examples/paper-sample.bch` through `verify_paper.py` and paper observe checks.
- [National convention case C](./case-c-ruby-table.md) — `examples/case-c.bch` ruby, table caption, kenten.
- [Omitted style UA default](./style-ua-default.md) — CLI typesets without `style:` using the `article` UA default.
- [JLREQ NOTE measurement](./jlreq-note.md) — frozen `fixtures/jlreq` manuscripts against Appendix A, Table 1, and Japanese figures.
- [UML notation figures](./uml-notation.md) — `uml:` manuscripts judged from CLI PDFs against UML 2.5.1.
- [TikZ picture figures](./tikz-picture.md) — `picture:` manuscripts judged from CLI PDFs against the TikZ manual.