# LATINREQ traceability

Requirement source: W3C Working Draft WD-dpub-latinreq-20140930 in `~/Documents/latinreq-corpus`.
Frozen range: [latinreq-scope.json](latinreq-scope.json).
Machine-readable rows: [latinreq-traceability.json](latinreq-traceability.json).

The compliance range is not the full Working Draft dump. It is Appendix C hyphen minima and language hyphenation, Appendix C widow wording, and the English punctuation table. Typical 4.1.1 rows and TK Justification algorithms stay open.

TK chapters, publisher differences, `should`-strength preference, and notation gaps stay in [latinreq-open-choices.md](latinreq-open-choices.md).

Official product promise stays `platform_closure_ids` in [house-style-execution-plan.json](house-style-execution-plan.json). Whether that promise later names LATINREQ rows is a separate claim-wording decision.

Each in-scope row has a manuscript and a PDF paint oracle.

## Procedure

1. Land with `python3 ~/Documents/latinreq-corpus/scripts/lookup.py`.
2. Read only the landed item, then the matching Working Draft figure if the item cites one.
3. Keep Editor's Draft notes as a diff. Do not mix them into Working Draft wording.
4. Verify PDF paint oracles (not `pdftotext`).

Characterization tests pin current engine output. Compliance checks judge PDFs against the frozen Working Draft range.

```bash
python3 tools/latinreq_scope.py --check
swift build -c release
python3 tools/measure_latinreq.py --skip-build --out .audit/latinreq-compliance
python3 tools/check_latinreq_oracles.py .audit/latinreq-compliance/measure.json
swift test --filter characterization
```

Public CI runs the same commands without the corpus. `--check` then reads the frozen files only.
