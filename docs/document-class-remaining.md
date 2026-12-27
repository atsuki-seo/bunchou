# Document class remaining items

Items closed in the 2026-12-27 follow-up (recommended choices).

| Item | Resolution |
| --- | --- |
| Journal `16\JQ` heading | `headingLevel1SizePt` on `jp-journal-2col` |
| Open policy decisions | `policy` blocks in JSON + `docs/document-class-spec.md` Closed decisions |
| Journal manuscript type | `manuscript-type:` key |
| English affiliation | `affiliation-en:` key |
| Author size override | Already `font-size` / `line-height` (see `override-contract.md`) |
| Sugaku / JPS page class | Body-metrics-only policy |
| Submission folio / running head | Not emitted; `policy.submissionFolio` false |
| Class file location | Bundle `DocumentClasses/` |

Still out of scope for typesetting.

| Item | Why |
| --- | --- |
| Journal 24 vs jsample 26 glyphs | Margin-key recommendation kept; gap is font/metrics not margins alone |
| JPS 25 vs 26 glyphs | Same |
| Running heads and folios on final trim | `contract` only |
| B5 and magazine trim | `contract.finalTrim` only |
| PDF/UA | Not a society submission requirement in sources |
| `pdffonts sub no` | CID font embedding behaviour |
| Narrow column overfull | Recorded, not hidden |
| Taikai two-page minimum | Manuscript length, not layout class |