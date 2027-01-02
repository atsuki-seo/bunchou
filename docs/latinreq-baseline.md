# LATINREQ baseline measurement

Characterization of `language: en` PDFs before the freeze cut. These numbers pin the old engine. They are not compliance.

Measured from PDF `Tm` positions on `article-2col-tight`. Manuscripts: `examples/english-paper-sample.bch`, `examples/coverage-western.bch`. Probe: `fixtures/latinreq/widow-probe.bch`.

Observed before glue and widow defaults, after hyphen penalty width was still zero:

| Manuscript | Space median (pt) | Space stdev | Hyphen lines | Overfull lines | Median shortfall (pt) |
| --- | --- | --- | --- | --- | --- |
| english-paper-sample | 3.19 | 0.004 | 3 | 1 (`composit-`, 2.71 pt) | 16.5 |
| coverage-western | 3.19 | 0.004 | 3 | 0 | 17.8 |

Spaces were fixed boxes. Justified lines did not fill the column. One hyphenated line painted past the column edge because the discretionary hyphen had no penalty width.

After the hyphen-width fix, overfull on that sample went to 0. Spaces stayed fixed until glue shipped.
