# Contract checklist (Design Alpha)

**Status: consumed** for goal closure. Evidence below.

## Deleted / replaced

| Item | Replacement / evidence |
| --- | --- |
| `Parser.parseV1Legacy`, `:::`, `#`/`##` body, `$$`, magic `## 謝辞`, root `\|` | `ParserV2.swift` + `Parser.parse` YAML-only (`rg` clean on `Sources/`) |
| Gate `examples/*-repr.txt`, `paper-sample.txt`, `case-c.txt`, layout-fill `.txt`, `with-extras.txt` | `examples/*.bch` only |
| `docs/authoring-redesign/**` | `docs/authoring-grammar.md` + `docs/authoring-v2/precedence.md`, `back-matter.md` |
| P0.3 flat preamble | removed (`Parser.parse` requires `---`) |

## Canonical author grammar

- [docs/authoring-grammar.md](../authoring-grammar.md)

## WP terminal verification (recorded)

| WP | Result |
| --- | --- |
| FM1–AU2 | `swift test` (64 tests) |
| IN1 | `run_math_verify.sh` via exit-check |
| TL1 | `.bch` in `examples/`; `tools/migrate_manuscript_v1_v2.py` |
| TL2 | `gen_layout_fill.py` → `.bch`; smoke `measure_house` |
| CONTRACT | `./tools/house_style_execution_ctl.sh exit-check` → **EXIT_MET** |