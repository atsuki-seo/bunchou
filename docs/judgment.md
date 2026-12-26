# Decision log

## 1. The 216 conditions in the verification repository

Match the current content. The current Bunchou rules were kept, the manuscripts were set again from the recorded measurements, and the results were remeasured.

- Count 216
- Match 0
- Mismatch 216
- The list is `output/replay216.txt`

First examples:

- The recorded first line of `JIS-punct-NotoSerifJP-Regular-chws-13L` was previously `0:11`; here it is `0:12`
- The remeasured `JIS-code-HiraMinProN-W3-13J` is `0:22`, against the recorded `0:24`

No change was made to force all 216 conditions to match.

## 2. Figures, mathematics, and references

Include them. The notation is:

- `図 パス キャプション`
- `数式 …`
- Inline `$…$`
- Lines `1. …` after `参考文献`
- `[1]` in the body

## 3. Japanese font for the society manuscript

Match this environment. MS P Gothic is not available here. Use Noto Serif JP.

Remeasurement:

- `NotoSerifJP-Regular.otf` SHA-256 `2c9a12dbd4f2408c4610c7ee84a108b62d7236c3775baed618c64d9cb44b2f04`
- Full font 6,210,492 bytes
- Subset of characters used in Draft C 33,996 bytes
- Draft C PDF 54,907 bytes
- Reset society sample 20,633 bytes
- Figure, mathematics, and reference example 122,521 bytes
- All are within 2 MB

Coordinates of the society sample PDF:

- Left body 20.00 mm
- Right column 108.50 mm
- Body start 71.37 mm
- English footnote 23.90 mm
- Title top 30.68 mm

## 4. Ruby in text copied from the PDF

Include it. In addition to visible ruby, place `《…》` immediately after the base text for extraction.

Draft C from `pdftotext`:

```
しめん

文字を紙面に並べる場合、約物の空きは自分で
《
し
め
ん
》
```
