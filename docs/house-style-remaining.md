# Remaining house-style items

These items stay open.

- Independent JPS final-magazine page style (submission compact profile is separate).
- Running heads, page numbers, received dates, volume, and issue.
- Exact final print trim.
- Overfull lines in a narrow column. The repair does not hide them. On `paper-sample.pdf` the listing brace reaches x=551.21, so the right margin is 15.55 mm against the 20 mm key.
- `article-2col-tight-repr.txt` has no English affiliation key. Guide 2.8.1 ii asks for Japanese and English affiliation.
- A short taikai sample stays on one page. The HTML asks for two pages. That is manuscript length, not a measured two-page body.
- Type 1 Latin Modern math fonts still report `sub no` in `pdffonts` while CID faces use six-letter subset tags.

## Decisions left to the author

- Default society style. The current default is the IPSJ Journal when an abstract or keywords are present.
- Whether *Sugaku* and the JPS journal are independent page styles or only font rules on the journal page.
- Whether a submission PDF carries running heads, page numbers, received dates, volume, and issue.
- Whether several author emails and manuscript type become new notation.
- Whether the journal keeps a final print size separate from submission A4.
- Whether PDF/UA or Tagged PDF is an acceptance condition. The society pages ask for selectable text and embedded fonts.

## Out of scope in this run

- Loading `.cls` files into Bunchou.
- Running an existing `.tex` file as the Bunchou input.
- Full TikZ.
- Exact final print dimensions.
