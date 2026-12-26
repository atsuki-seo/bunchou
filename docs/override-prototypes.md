# Author-override prototypes

Throwaway sources are in `/tmp/bunchou-override/src`. PDFs are in `output/override/prototypes/`. The prototype binary is discarded after the contract is chosen. Measurement used PDF Tf size, kana-line baselines, and full-line counts. `pdftotext` presence was not a pass.

Journal fill without an override: Tf 9.57 pt, leading 14.88 pt, 24 characters, 35 lines in the left column.

## Hierarchy after a body-size override

Override: journal `font-size: 10.5pt`, leading left at 14.88 pt.

- Keep society hierarchy, adopted: `size-keep-stay.pdf` and `cap-keep.pdf`. Body Tf 10.5 pt. Heading Tf 11.01 pt, ink 11.89 pt. Abstract Tf 8.84 pt. Caption Tf 8.10 pt. Reference ink 9.55 pt. Full line 22 characters.
- Scale hierarchy with the new body, discarded: `size-scale-stay.pdf` and `cap-scale.pdf`. Heading Tf 12.07 pt, ink 13.04 pt. Abstract Tf 9.69 pt. Caption Tf 8.88 pt. Reference ink 10.47 pt.

`ipsj.cls` sets section, abstract, caption, and reference sizes as absolute `JQ` values. A body override that also moved those sizes would leave the journal hierarchy. Keeping the society sizes matches the class. The heading then sits only 0.51 pt above a 10.5 pt body. That tightness is recorded, not clamped.

## Leading-only override and the two-column grid

Override: journal `line-height: 18pt`, body size left at 9.57 pt.

- Follow the new leading, adopted: `lead-follow.pdf` and `fill-lead.pdf`. Body leading 18.0 pt. Left column 28 lines. Display `(1)` to the next body line is 18.0 pt. Full line stays 24 characters.
- Keep the society grid, discarded: `lead-stay.pdf`. Body baselines differ by 29.76 pt, which is two 14.88 pt slots. Display take is 29.76 pt. The written 18 pt leading does not appear.

Line take and the two-column grid already use the body leading. A leading override that left the old grid in place would ignore the author's leading.

## Size-only override and leading

Override: journal `font-size: 10.5pt`.

- Keep society leading, adopted: `size-keep-stay.pdf` and `fill-size.pdf`. Leading 14.88 pt. Line gap 4.38 pt. Ink 11.34 pt. Full line 22 characters. Lines per column stay 35.
- Keep the society line gap, discarded: `size-keep-gap.pdf`. Leading 15.81 pt. Lines per column 34.

Character size and leading are separate manuscript keys. A size-only override that also changed leading would write a leading the author did not set.

## Key names

- `font-size` / `line-height`, adopted. `keys-css.pdf` with `10.5pt` and `18pt` set body Tf 10.5 pt and leading 18.0 pt.
- Short `size` / `leading`, discarded: `keys-short.pdf` produced the same PDF. `size` does not say character size.
- Unitless `font-size: 10.5`, observed: `keys-nounit.pdf` also produced Tf 10.5 pt and leading 18.0 pt in the prototype parser.

Existing keys use hyphenated names and a unit in the value, as in `margin-top: 30mm`. `font-size: 10.5pt` follows that pattern and names the em square.

## Range and invalid values, observed only

These PDFs were measured. No clamp and no error policy is adopted here.

- `fill-small.pdf`, `font-size: 6pt`, leading 14.88 pt: Tf 6.0 pt, ink 6.48 pt, 38 characters.
- `fill-large.pdf`, `font-size: 16pt`, leading 14.88 pt: Tf 16.0 pt, ink 17.28 pt. Ink exceeds leading.
- `fill-lead-small.pdf`, `line-height: 8pt`, size 9.57 pt: leading 8.0 pt, ink 10.34 pt. Ink exceeds leading.
- `fill-lead-large.pdf`, `line-height: 28pt`: leading 28.0 pt, 19 lines in the left column.
- `bad-keys.pdf`, `font-size: huge` and `line-height: wide`: those two keys did not apply. A leftover prototype key `size: 12pt` did apply, Tf 12.0 pt.
- `unknown.pdf`, `fontsize: 10.5pt`: ignored. Body stayed 9.57 pt on 14.88 pt.

Current preamble behavior for comparison: an unknown key is ignored. `margin-top` with a non-numeric value becomes 0.
