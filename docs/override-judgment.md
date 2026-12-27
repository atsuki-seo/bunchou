# Author-override judgment

The goal is a PDF whose society defaults come from `style:`, and whose body size and leading follow `font-size` and `line-height` when those keys are present.

## Adopted

- Omitted `style:` resolves to the UA default. Unknown names still throw at resolve.
- `style: journal-2col` keeps 9.574 pt on 14.882 pt. `style: physics-article` keeps 9.0 pt on 14.80 pt. `style: math-article` and `style: conference-2col` keep 10.5 pt on 16.5 pt.
- `font-size` and `line-height` override body size and leading. No CLI flags were added.
- A size-only override keeps society leading. A leading override moves line take and the two-column grid.
- Heading, caption, abstract, and references keep society sizes.
- `font-size` and `line-height` require a positive number and `pt`.
- A resolved body whose ink height is at least the leading is rejected. Ink height is 1.08 times the body em square.

## Tests added

- `parseFontSizeAndLineHeight` reads `10.5pt` and `18pt`.
- `parseRequiresStyle` expects a throw when `style:` is absent.
- `tools/measure_house.py --layout` accepts `--size` and `--leading` for override rows. Body Tf is chosen from kana ink, so a 10.5 pt author line is not mistaken for a 10.5 pt body.

Before the fix, size and leading override checks failed, and the parser test did not compile. After the fix those checks pass.

## Regression

Rebuilt `examples/conference-2col-sample.txt` and `examples/case-c.txt`. `tools/observe_paper.py` passed 27 of 27. Line-start prohibition, ruby, emphasis dots, and the taikai title remain. `swift test` passed 13 tests.

## Pass

Default journal, taikai, *Sugaku*, and `style: physics-article` keep the previous body metrics. Override PDFs use the written size and leading. Added tests pass. Existing Japanese PDFs keep the observed features.
