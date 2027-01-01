# Author-override remaining items

## Closed

- Override range. After size and leading are resolved, Japanese ink height must stay below the leading. Ink height is 1.08 times the body em square. 13.5 pt on journal leading 14.88 pt is accepted. 13.8 pt is rejected. 10.4 pt leading with the journal 9.57 pt body is accepted. 10.0 pt leading is rejected.
- Invalid or unitless values. `font-size` and `line-height` require a positive number and `pt`. Other values are parse errors.

## Known leftovers

- Journal full lines still hold 24 kana characters against `jsample.pdf` 26. Column width stays with the class margins, or with CLI `--margin-*`.
- JPS full lines still hold 25 kana characters against the printed guide 26.
- Journal heading size is still `1.15 ×` house body, 11.01 pt. `jsample.pdf` section size is `16\JQ`, 11.784 pt.
- A journal body override to 10.5 pt leaves that 11.01 pt heading only 0.51 pt larger than the body.
- Narrow two-column overfull stays recorded by `--layout` as `right-edge`.
- *Sugaku* submission samples stay A4. Published *Sugaku* B5 trim stays out of scope.
- `sugaku` `sample.pdf` Tf list does not contain the class size 9.318 pt. Bunchou *Sugaku* keeps 10.5 pt on 16.5 pt.
- CLI `--margin-top` still turns a non-numeric value into 0. YAML `margin-top:` is rejected.
