# Manuscript requires a style field

Typesetting needs a resolved style: manuscript `style:`, CLI `--style`, or `bunchou.toml` `default_style`. Missing style after resolve is a user-visible error (`style がない`).

## Sub-features

- `style-missing-exit` `bunchou` fails on a manuscript with title but no style.
- `style-present-ok` minimal valid journal manuscript succeeds.

## How to get to it (user POV)

- Submit any `.txt` manuscript without a `style:` line in the preamble; Bunchou refuses to typeset.

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- `SCRATCH=/tmp/bunchou-verify-$RUN_ID`.

- **Write bad manuscript.** `printf '%s\n' 'title: 例' 'abstract: 概要' '本文' > "$SCRATCH/no-style.txt"`.
- **Expect failure.** `bunchou-verify-ctl typeset "$SCRATCH/no-style.txt" "$SCRATCH/no-style.pdf"` must exit non-zero; stderr or stdout mentions missing style (`style がない`).
- **Good control.** `printf '%s\n' 'style: jp-journal-2col' 'title: 例' 'abstract: 概要' '本文' > "$SCRATCH/ok.txt"` then typeset to `$SCRATCH/ok.pdf`; exit `0`.

Formal randomized coverage lives in `FormalParserStyleTests` via `tools/formal/run_parser_style.sh` (see `verify-formal-parser-style` skill).

## Gotchas

- Other preamble errors (invalid `font-size`) can throw before the style check; this feature uses only safe preamble keys.
- Exit code may be a generic Swift error; assert on message text, not only code.