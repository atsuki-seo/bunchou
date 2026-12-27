# Author-override contract

The goal is a PDF whose body size and leading come from `style:` unless the manuscript sets `font-size` or `line-height`.

## Sources

- `docs/override-sources.md` records `ipsj.cls`, `jsample.pdf`, `sugaku.cls`, `sample.pdf`, JPS rules, the 89th convention guide, and `ipsjguide.pdf`.
- Character size is the Japanese em square. Leading is the baseline distance. Line gap is leading minus character size. Line take is the body-line count reserved for a heading or a display formula.

## Agreed premises

- Authors set character size and leading with manuscript keys. The CLI gains no size or leading flags.
- Omitted `style:` uses the UA default (`article` tokens). The manuscript record keeps an empty `style:` until the author sets one.
`article`, `article-2col-tight`, and `article-2col-compact` keep distinct body metrics and numbering rules. They are not interchangeable page styles.
- Journal submission stays A4. Final print trim is out of scope.

## Adopted override rules

- `style: article-2col-tight` keeps body 9.574 pt on 14.882 pt. `style: article-2col-compact` keeps 9.0 pt on 14.80 pt. `style: article` and `style: article-2col` keep 10.5 pt on 16.5 pt.
- `font-size` replaces the body em square. `line-height` replaces body leading.
- A size-only override keeps the stylesheet leading. A leading-only override keeps the stylesheet body size.
- A leading override also moves line take and the two-column baseline grid to the new leading.
- Heading, caption, abstract, and reference sizes stay at the stylesheet hierarchy. They do not scale with `font-size`.
- Keys are `font-size` and `line-height`, with a `pt` value, in the same hyphenated preamble as `margin-top`.
- Each override value must be a positive number with `pt`. A missing unit, another unit, a non-number, zero, or a negative value is a parse error.
- After size and leading are resolved, the manuscript is rejected when Japanese ink height is at least the leading. Ink height is 1.08 times the body em square, matching the PDF bbox height of Noto Serif JP body lines. Values are not clamped.

## Discarded alternatives

See `docs/override-prototypes.md`.

- Scale hierarchy with the overridden body.
- Keep the stylesheet grid after a leading-only override.
- Keep the stylesheet line gap after a size-only override.
- Short keys `size` and `leading`.

## Closed after the prototype

- Override range is not a band around the stylesheet default. The limit is ink versus leading.
- Invalid and unitless values are parse errors.
