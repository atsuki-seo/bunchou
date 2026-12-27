# letter-article measure

Compare Bunchou output against an external reference PDF with `tools/measure_house.py`. Do not commit the reference file.

## Build output

```bash
swift build -c release
.build/release/bunchou examples/letter-article-sample.txt -o output/letter-article-sample.pdf
```

## Compare to bitcoin.org reference (URL, not vendored)

```bash
python3 tools/measure_house.py --layout letter-article output/letter-article-sample.pdf
python3 tools/measure_house.py --layout letter-article --reference https://bitcoin.org/bitcoin.pdf
```

The first command checks the Bunchou PDF. The second downloads the reference for the same layout profile (10 pt body, 12 pt leading, Latin line detection). Tighten tokens in `StyleBundle` when these runs disagree.

## Local reference path

```bash
python3 tools/measure_house.py --layout letter-article --reference /path/to/reference.pdf
```