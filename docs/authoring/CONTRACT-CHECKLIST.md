# Contract checklist (Design Alpha)

**Status: consumed** for goal closure. Evidence below.

## Deleted / replaced

| Item | Replacement / evidence |
| --- | --- |
| Flat preamble parser, `:::`, `#`/`##` body, `$$`, magic `## 謝辞`, root `\|` | `Parser.parse` requires YAML front matter (`rg` clean on `Sources/`) |
| Gate `examples/*-repr.txt`, `paper-sample.txt`, `case-c.txt`, layout-fill `.txt`, `with-extras.txt` | `examples/*.bch` only |
| `docs/authoring-redesign/**` | `docs/authoring-grammar.md` + `docs/authoring/precedence.md`, `back-matter.md` |
| Flat `key: value` preamble | removed (`Parser.parse` requires `---`) |

## Canonical author grammar

- [docs/authoring-grammar.md](../authoring-grammar.md)

## WP terminal verification (recorded)

| WP | Result |
| --- | --- |
| FM1–AU2 | `swift test` (64 tests) |
| IN1 | `run_math_verify.sh` via exit-check |
| TL1 | `.bch` in `examples/`; `tools/migrate_flat_manuscript.py` |
| TL2 | `gen_layout_fill.py` → `.bch`; smoke `measure_house` |
| CONTRACT | `./tools/house_style_execution_ctl.sh exit-check` → **EXIT_MET** |
