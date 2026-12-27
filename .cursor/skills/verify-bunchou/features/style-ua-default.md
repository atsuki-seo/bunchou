# Manuscript omits style (UA default)

When the manuscript, CLI, and `bunchou.toml` all omit a style name, Bunchou applies the UA default geometry and composition tokens of `article`. The resolved manuscript keeps an empty `style:` field. Unknown `style:` names still fail at resolve.

## Sub-features

- `style-missing-ok` minimal manuscript without `style:` typesets with A4 single-column 25 mm margins.
- `style-unknown-fail` a bogus `style:` name still exits non-zero.

## How to get to it (user POV)

- Omit `style:` from a short Japanese article; PDF matches the shipped `article` sample class on paper setup.
- Set `style: not-a-real-class`; Bunchou refuses to typeset.

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- `SCRATCH=/tmp/bunchou-verify-$RUN_ID`.

- **UA default.** `printf '%s\n' 'title: 例' 'abstract: 概要' '本文' > "$SCRATCH/no-style.txt"` then `bunchou-verify-ctl typeset "$SCRATCH/no-style.txt" "$SCRATCH/no-style.pdf"`; exit `0`.
- **Unknown style.** `printf '%s\n' 'style: not-a-real-class' 'title: 例' '本文' > "$SCRATCH/bad-style.txt"`; typeset must exit non-zero; stderr mentions unknown style.
- **Explicit reference style.** `printf '%s\n' 'style: article-2col-tight' 'title: 例' 'abstract: 概要' '本文' > "$SCRATCH/ok.txt"` then typeset to `$SCRATCH/ok.pdf` (verify ctl passes `--style-path examples/styles`); exit `0`.

Formal randomized coverage lives in `FormalParserStyleTests` via `tools/formal/run_parser_style.sh` (see `verify-formal-parser-style` skill).

## Gotchas

- Other preamble errors (invalid `font-size`) can throw before layout; use only safe preamble keys for the UA default check.
- Exit code may be a generic Swift error; assert on message text for unknown-style failures.