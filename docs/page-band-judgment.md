# Page band placement judgment

Bands use kihon- or media-relative anchors (`marginTop`, `marginBottom`, `pageTop`, …). The basic text frame (`KihonFrame`) comes only from class margins and column geometry; `band-<slot>:` literals are painted in the margin bands at `flushPage` and do not reserve space inside kihon.

## Kihon invariant

Regression: `bandLiteralsDoNotShiftFirstBodyHeadingY` compares the layout Y of the first body heading glyph (`# 印`) on `article-2col-tight` with and without `band-top-center` / `band-bottom-left` literals; the delta must be below 0.01 pt.

Historical PDF measure (legacy `header:` / `footer:` era, `pdftotext -bbox`, first body token `方法`): `yMin` 215.8896 pt with and without band text — bands did not reserve kihon space.

Bands ignore `trim:`; the same literals appear on every flushed page when the class defines matching `pageStyle.slots` entries.