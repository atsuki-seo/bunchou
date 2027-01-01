# JLREQ traceability

Requirement source: W3C NOTE-jlreq-20200811 in `~/Documents/jlreq-corpus`.
Frozen range: [jlreq-scope.json](jlreq-scope.json).
Machine-readable rows: [jlreq-traceability.json](jlreq-traceability.json).

The compliance range is not the 6895-item corpus dump. It is:

- NOTE rows whose Japanese body has must-not or principle strength
- supporting character classes
- Appendix table 1, 2, 3, and 6 cells
- figures cited by those normative rows

`望ましい`, `してもよい`, tables 4 and 5, and hanging punctuation stay in [jlreq-open-choices.md](jlreq-open-choices.md).

Official product promise stays `platform_closure_ids` in [house-style-execution-plan.json](house-style-execution-plan.json). Whether that promise later names JLREQ rows is a separate claim-wording decision.

Each in-scope row has a manuscript and a PDF paint oracle, or an author-facing gap when Bunchou has no notation for that row.

## Procedure

1. Land with `python3 ~/Documents/jlreq-corpus/scripts/lookup.py`.
2. Read only the landed inventory row or Japanese figure or table image.
3. Implement or fixture Bunchou when closing a landed must-not or principle row the engine already supports.
4. Verify PDF paint oracles (not `pdftotext`).

Characterization tests pin current engine output. Compliance checks judge PDFs against the frozen NOTE range.

```bash
python3 tools/jlreq_scope.py --check
swift build -c release
python3 tools/measure_jlreq.py --skip-build --skip-tex --out .audit/jlreq-compliance
python3 tools/check_jlreq_oracles.py .audit/jlreq-compliance/measure.json
swift test --filter characterization
```

Public CI runs the same commands without the corpus. `--check` then reads the frozen files only. Measurement reads `tools/jlreq_measure_data.json`. Rebuild the frozen matrix and measure data from the local corpus with `python3 tools/jlreq_scope.py --write` and `python3 tools/generate_jlreq_tables.py`.
