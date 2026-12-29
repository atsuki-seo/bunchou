# House-style matrix

Each row names the source clause, the obligation, the manuscript stage, the society, the test, the measurement, and the verdict.

Verdicts: 適合, 未実装, 実装済みだが不一致, 退行, 対象外, 好みの判断.

Measurements are from 2026-12-26. `pdftotext` presence alone is not a pass.

## IPSJ Journal

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| J1 | Japanese and English title, author, affiliation | Guide 2.8.1 i–ii | 必須 | 投稿用 | society | `article-2col-tight-repr.pdf` text | both titles present | 適合 |
| J2 | Manuscript type at the left of the title | Guide 2.8.1 i | 必須 | 投稿用 | society | `article-2col-tight-repr.pdf` text | `研究論文` left of title | 適合 |
| J3 | Japanese abstract and English abstract | Guide 2.8.1 iii–iv | 必須 | 投稿用 | society | 概要 / Abstract | both present | 適合 |
| J4 | Keywords | jsample 4.2.4 | 見本のみ | 投稿用 | society | キーワード | present, same left as abstract, dx=0.00 pt | 適合 |
| J5 | Japanese punctuation ． and ， | Guide 2.8.4 (7) | 必須 | 投稿用 | Japanese | manuscript text | author supplies the marks | 対象外 |
| J6 | Heading hierarchy | jsample 4.3.1 | 見本のみ | 投稿用 | society | headings | `article-2col-tight-repr.pdf` sets `1. 方法` | 適合 |
| J7 | Footnotes | jsample 4.3.7 | 見本のみ | 投稿用 | society | case-c note | note mark and foot note present | 適合 |
| J8 | Display math, fixed indent, not centered | ipsj.cls mathindent 1zw; jsample 4.4.2 | 必須 | 投稿用 | math | gamma x minus column left | jsample 9.57 pt; Bunchou 10.50 pt; discarded center gamma x=144.38 | 適合 |
| J9 | Figure caption under the figure, Japanese and English | Guide 2.8.4 (6); jsample 4.5 | 必須 | 投稿用 | float | caption y vs figure | 図1 below the axes | 適合 |
| J10 | Table caption above the table, Japanese and English | jsample 4.6 | 必須 | 投稿用 | float | caption y vs cell | `paper-sample.pdf`: 表1 y=305.0, 質量 y=352.4. `article-2col-tight-repr.pdf`: 表1 y=616.4, 質量 y=663.8 | 適合 |
| J11 | Spanning figure as `figure*` at the top | jsample 4.5, page 6 | 見本のみ | 投稿用 | float | span figure | `article-2col-tight-repr.pdf` page 2 starts with the spanning figure | 適合 |
| J12 | Two-column baseline alignment | jsample 4.3.2 | 必須 | 投稿用 | society | PDF baseline y | plain two-column sample: 33 of 34 right-column text baselines match the left column within 0.4 pt | 適合 |
| J13 | References at the end, `[n]` | Guide 2.8.4 (4); jsample | 必須 | 投稿用 | society | list after 参考文献 | `[1]` after the repair; was `1.` | 適合 |
| J14 | Acknowledgments | Guide 2.8.1 vi | 推奨 | 投稿用 | society | `## 謝辞` | `article-2col-tight-repr.pdf` sets 謝辞 | 適合 |
| J15 | Appendix | Guide 2.8.1 viii | 推奨 | 投稿用 | society | `## 付録` | `article-2col-tight-repr.pdf` sets 付録 and `A. 測定の補足` | 適合 |
| J16 | Cases keep two columns | readable math | 必須 | 投稿用 | math | cases column gap | before collapsed `𝑥𝑥`; after gap=16.30 pt | 適合 |

## IPSJ published sample (audit, not platform closure)

Rows here trace society samples against [page-band-spec.md](page-band-spec.md) extension points. They are **not** in `platform_closure_ids`; pass/fail is recorded for audit only.

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| J17 | IPSJ jsample p.1 furniture cross-check | jsample page 1 | 見本のみ | 最終原稿 | society | jsample page 1 PDF | not in platform_closure_ids | 対象外 |

## National Convention

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | A4 | manuscript.html §3 | 必須 | 投稿用 | PDF | pdfinfo | 595.28×841.89 | 適合 |
| T2 | Two pages, two columns | manuscript.html §3 | 必須 | 投稿用 | society | page count | a short sample stays on 1 page | 対象外 |
| T3 | Margins 30/25/20/20 mm, gap 7 mm, as a guide | manuscript.html §3 | 推奨 | 投稿用 | society | manuscript keys | examples set those keys | 適合 |
| T4 | No page number | manuscript.html §3 | 必須 | 投稿用 | society | page text | no folio | 適合 |
| T5 | Embedded fonts | manuscript.html §5 | 必須 | 投稿用 | PDF | pdffonts emb | all yes | 適合 |
| T6 | Selectable text through ToUnicode | manuscript.html; ISO 32000 9.10.3 | 必須 | 投稿用 | PDF | ToUnicode count | article-2col-sample ToUnicode=3 | 適合 |
| T7 | File size at most 2 MB | manuscript.html §4 | 必須 | 投稿用 | PDF | byte size | paper-sample 145,860 bytes | 適合 |
| T8 | No security | manuscript.html §4–5 | 必須 | 投稿用 | PDF | pdfinfo Encrypted | no | 適合 |
| T9 | English title and affiliations at the foot | ipsjguide.pdf | 見本のみ | 投稿用 | society | article-2col-sample page | present | 適合 |

## Sugaku

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | Numbered sections and theorem-like heads | sugaku-kitei II.2 | 必須 | 投稿用 | society | article-repr | `1 導入`, `定義 1.1`, `定理 1.1` | 適合 |
| S2 | Proofs | sample.tex; published p.337 | 必須 | 投稿用 | society | 証明 and □ | present | 適合 |
| S3 | Upright operators | sugaku-kitei appendix II.8 | 必須 | 投稿用 | math | sin, log | upright in article-repr | 適合 |
| S4 | References at the end | sugaku-kitei II.2 | 必須 | 投稿用 | society | 参考文献 | present | 適合 |
| S5 | Avoid footnotes | sugaku-kitei II.2 | 推奨 | 投稿用 | society | notes | engine still supports notes | 適合 |
| S6 | Independent *Sugaku* page style | sample.pdf | 見本のみ | 投稿用 | society | `article-sugaku` class JSON | `examples/styles/article-sugaku.json` | 適合 |

## JPS journal

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| P1 | Italic physical quantities | toukou-kitei 2.5 2) | 必須 | 投稿用 | math | article-2col-compact-repr `𝐽` | italic math letters | 適合 |
| P2 | Upright operators, units, differential | toukou-kitei 2.5 2) | 必須 | 投稿用 | math | sin, kg, dx | upright; `\mathrm{d}` sets d | 適合 |
| P3 | SI units | toukou-kitei 2.4 | 必須 | 投稿用 | society | manuscript | author supplies SI | 対象外 |
| P4 | Magazine two-column page | published 78(3) | 見本のみ | 最終原稿 | society | published PDF | not a submission class | 対象外 |

## Japanese, math, PDF

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| L1 | Line-start prohibition | JLREQ | 必須 | both | Japanese | case-c line starts | no prohibited start | 適合 |
| L2 | Ruby and emphasis dots | JLREQ; case-c | 必須 | both | Japanese | ruby y vs base y | ruby 220.4–226.1, base 225.4–236.8 | 適合 |
| M1 | Display fraction stacks | TeXbook App. G; MATH | 必須 | both | math | num y vs den y | span 25.65 pt | 適合 |
| M2 | Diagram arrows and labels | readable math | 必須 | both | math | A–B gap | `paper-sample.pdf` after repair 31.99 pt | 適合 |
| F1 | PDF figure as Form XObject | ISO 32000 8.10 | 必須 | both | PDF | `/Subtype /Form` | paper-sample forms=1 | 適合 |
| F2 | Embedded fonts subset (`pdffonts sub yes`) | acceptance.md §5 | 必須 | 投稿用 | PDF | pdffonts | CID OpenType `sub yes` via six-letter tag | 適合 |
| UA1 | PDF/UA (Tagged PDF) | ISO 14289 | 推奨 | both | PDF | — | v1 platform skip | 意図的スキップ |

## Western

| ID | Requirement | Source | Obligation | Stage | Layer | Test | Measurement | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| W1 | 1-column leading | letter-measure | 必須 | 投稿用 | western | letter + western manuscript | `measure_house --layout letter` leading vs class JSON ±0.05 pt | 適合 |
| W2 | 2-column leading | document-class-measure | 必須 | 投稿用 | western | `article-2col-tight` + `english-paper-sample.txt` | same probe on Latin body lines | 適合 |
| W3 | Decimal headings | composition decimalDot | 必須 | 投稿用 | western | W2 PDF | pdftotext shows `1.` prefix | 適合 |
| W4 | Overfull proxy | verify_western_profile | 必須 | 投稿用 | western | W2 PDF | words with `xMax` past `columnRightPt` below H0 (hyphen on) | 適合 |
| W5 | Platform non-regression | house-style platform | 必須 | 投稿用 | society/pdf | `run_house_style_smoke.sh` + `verify_paper` on paper-sample | existing gates pass | 適合 |
| W-SK1 | OpenType shaping (HarfBuzz) | v1 out of scope | — | — | western | — | engine shaping | 対象外 |
| W-SK2 | Microtypography (protrusion / expansion) | v1 out of scope | — | — | western | — | font expansion | 対象外 |
