<p align="center">
  <img src="docs/bunchou-icon.png" alt="Bunchou" width="128" height="128" />
</p>

<h1 align="center">Bunchou</h1>

<p align="center">Typesetting engine for Bunchou manuscripts. Manuscript in, PDF out.</p>

## Overview

Bunchou writes a PDF document from a Bunchou manuscript and a document class. This page is for people who typeset manuscripts.

A manuscript is a `.bch` file. The first line is `---`. YAML front matter sits between that line and a closing `---`. The body follows. A manuscript names a class with `profile:`. When `profile:` is omitted, Bunchou uses the bundled `article` class.

A document class is JSON. The engine ships `article` as `Sources/BunchouCore/DocumentClasses/article.json`. Paper, columns, and margins come from the class. Reference classes live in `examples/styles/` and need `--style-path`.

Manuscript syntax is in [Authoring grammar](docs/authoring-grammar.md). Class fields are in [Document class specification](docs/document-class-spec.md). The first manuscript to typeset is [examples/first-manuscript.bch](examples/first-manuscript.bch).

<details>
<summary><code>examples/first-manuscript.bch</code></summary>

```bch
---
language: en
title: First manuscript
authors:
  - name: Author Name
---
= Introduction

This is a short article. Edit the title, the author, and this paragraph, then typeset the file again.
```

</details>

<details>
<summary><code>Sources/BunchouCore/DocumentClasses/article.json</code></summary>

```json
{
  "canonicalName": "article",
  "paper": "A4",
  "pageWidthPt": 595.28,
  "pageHeightPt": 841.89,
  "defaultColumns": 1,
  "marginTopMM": 25,
  "marginBottomMM": 25,
  "marginLeftMM": 25,
  "marginRightMM": 25,
  "columnGapMM": 7,
  "body": {
    "fontSize": 10.5,
    "lineHeight": 16.5,
    "captionSize": 9.45,
    "abstractSize": 9.975,
    "abstractLeading": 15.225,
    "referenceSize": 9.45
  },
  "tableCellPadEm": 0.5,
  "frontMatter": "article",
  "composition": {
    "heading": "sectionTheorem",
    "theorem": "perSection",
    "referenceList": "decimal",
    "displayMath": "center"
  },
  "heading": "sectionTheorem",
  "theoremNumbering": "perSection",
  "displayMathIndented": false,
  "referenceBracket": false,
  "policy": {
    "authorMayOverride": ["font-size", "line-height", "text-align"],
    "pageGeometry": "submission-trim-only"
  },
  "contract": {
    "submissionTrim": "A4",
    "finalTrim": "B5"
  },
  "measurement": {
    "charsPerLineAtDefaultMargins": 43,
    "referenceCharsPerLine": 45
  },
  "notes": {
    "endnote": {
      "idPrefix": "+",
      "markSymbol": "fullwidth-asterisk",
      "placement": "document"
    }
  },
  "pageStyle": {
    "slots": {
      "top-center": {
        "fontSizePt": 8.5,
        "reference": "marginTop",
        "offsetMM": 4,
        "align": "center"
      },
      "top-right": {
        "fontSizePt": 9.24872,
        "reference": "marginTop",
        "offsetMM": 2,
        "align": "right",
        "role": "latinRoman"
      }
    }
  }
}
```

</details>

`examples/first-manuscript.bch` omits `profile`, so Bunchou uses bundled `article` in `Sources/BunchouCore/DocumentClasses/article.json`. A manuscript that sets `profile` to a reference class needs `--style-path`.

## Install

Install from the GitHub Release archives. Supported hosts are Linux x86_64, Linux aarch64, macOS arm64, Windows x86_64, and Windows aarch64. Intel Mac is not in this release.

Download `SHA256SUMS` with the archive, then check the file you downloaded.

### Linux x86_64

```bash
curl -fsSL -o bunchou-linux-x86_64.tar.gz \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-linux-x86_64.tar.gz
curl -fsSL -o SHA256SUMS \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/SHA256SUMS
grep ' bunchou-linux-x86_64.tar.gz$' SHA256SUMS | sha256sum -c
tar -xzf bunchou-linux-x86_64.tar.gz
cd bunchou-linux-x86_64
```

### Linux aarch64

```bash
curl -fsSL -o bunchou-linux-aarch64.tar.gz \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-linux-aarch64.tar.gz
curl -fsSL -o SHA256SUMS \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/SHA256SUMS
grep ' bunchou-linux-aarch64.tar.gz$' SHA256SUMS | sha256sum -c
tar -xzf bunchou-linux-aarch64.tar.gz
cd bunchou-linux-aarch64
```

### macOS arm64

```bash
curl -fsSL -o bunchou-macos-arm64.tar.gz \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-macos-arm64.tar.gz
curl -fsSL -o SHA256SUMS \
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/SHA256SUMS
grep ' bunchou-macos-arm64.tar.gz$' SHA256SUMS | shasum -a 256 -c
tar -xzf bunchou-macos-arm64.tar.gz
cd bunchou-macos-arm64
```

### Windows x86_64

```powershell
curl.exe -fsSL -o bunchou-windows-x86_64.zip `
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-windows-x86_64.zip
curl.exe -fsSL -o SHA256SUMS `
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/SHA256SUMS
$expected = ((Select-String -Path SHA256SUMS -Pattern ' bunchou-windows-x86_64.zip$').Line -split '\s+')[0]
$actual = (Get-FileHash bunchou-windows-x86_64.zip -Algorithm SHA256).Hash
if ($expected.ToUpper() -ne $actual) { throw 'checksum mismatch' }
& "$env:SystemRoot\System32\tar.exe" -xf bunchou-windows-x86_64.zip
cd bunchou-windows-x86_64
```

### Windows aarch64

```powershell
curl.exe -fsSL -o bunchou-windows-aarch64.zip `
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-windows-aarch64.zip
curl.exe -fsSL -o SHA256SUMS `
  https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/SHA256SUMS
$expected = ((Select-String -Path SHA256SUMS -Pattern ' bunchou-windows-aarch64.zip$').Line -split '\s+')[0]
$actual = (Get-FileHash bunchou-windows-aarch64.zip -Algorithm SHA256).Hash
if ($expected.ToUpper() -ne $actual) { throw 'checksum mismatch' }
& "$env:SystemRoot\System32\tar.exe" -xf bunchou-windows-aarch64.zip
cd bunchou-windows-aarch64
```

The unpacked directory keeps `bunchou` beside `fonts/`, `Bunchou_BunchouCore.bundle`, and `examples/`. macOS also keeps `lib/` beside the binary. Windows keeps DLLs beside `bunchou.exe`. Add that directory to `PATH` to launch the real binary from another working directory.

On Linux and macOS:

```bash
export PATH="$PWD:$PATH"
```

On Windows:

```powershell
$env:PATH = "$PWD;$env:PATH"
```

A Homebrew formula is in [packaging/homebrew/bunchou.rb](packaging/homebrew/bunchou.rb). A WinGet portable manifest is in [packaging/winget/](packaging/winget/). That manifest sets `ArchiveBinariesDependOnPath` so a later WinGet install can put the unpack directory on `PATH` instead of a `Links` symlink. Until those catalogs publish the package, install from the archives above.

## Release archive

Unpack a release archive and run:

```bash
./bunchou examples/first-manuscript.bch -o output/first-manuscript.pdf
```

On Windows:

```powershell
.\bunchou.exe examples\first-manuscript.bch -o output\first-manuscript.pdf
```

That command writes `output/first-manuscript.pdf`. The archive already contains the native `bunchou` binary, the pinned Noto JP and Latin Modern fonts, `examples/first-manuscript.bch`, `examples/coverage-journal-tight.bch`, `examples/styles`, and `examples/figures/decay.pdf`. Running the first-manuscript command does not need Swift, Python, TeX Live, Ghostscript, `pdfinfo`, or `sha256sum`. `examples/first-manuscript.bch` omits `profile`, so Bunchou uses the bundled `article` class. Do not pass `--style-path`.

## Write a manuscript

Create a `.bch` file. The first line must be `---`. This is a complete first manuscript:

```bch
---
language: en
title: First manuscript
authors:
  - name: Author Name
---
= Introduction

This is a short article. Edit the title, the author, and this paragraph, then typeset the file again.
```

Save that text as `my-paper.bch` in the unpacked directory, then run:

```bash
./bunchou my-paper.bch -o output/my-paper.pdf
```

On Windows:

```powershell
.\bunchou.exe my-paper.bch -o output\my-paper.pdf
```

The PDF is `output/my-paper.pdf`. A manuscript that omits `profile`, or that sets `profile: article`, uses the bundled `article` class. Do not pass `--style-path`.

A manuscript that sets `profile` to a reference class needs `--style-path`. The packed journal sample uses `profile: article-2col-tight`:

```bash
./bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf
```

On Windows:

```powershell
.\bunchou.exe examples\coverage-journal-tight.bch --style-path examples\styles -o output\coverage-journal-tight.pdf
```

If typesetting fails, read stderr.

- `manuscript must start with YAML front matter ---` means the first line is not `---`.
- `cannot parse YAML front matter` means the YAML block is empty or invalid.
- `unknown style: article-2col-tight` means the manuscript names a reference class and `--style-path` is missing.
- `cannot read manuscript …: no such file` means the path is wrong.
- `font not found` means the pinned fonts are not beside the manuscript, the current directory, or the `bunchou` binary.

Syntax is in [Authoring grammar](docs/authoring-grammar.md).

## Fonts

A developer checkout places the pinned Noto JP and Latin Modern OTFs into `fonts/`:

```bash
tools/fetch_release_fonts.sh
```

The script writes `fonts/` by default. Pass a directory to write the same files somewhere else, for example when packing a release archive. The locator reads `fonts/` beside the manuscript, the current directory, or the `bunchou` binary. The script skips a file whose SHA-256 already matches the pin. If TeX Live or TinyTeX already has an unmodified Latin Modern file with that pin, the script copies it. Otherwise it downloads the files.

The Japanese serif face must be the pinned **Noto Serif JP** file. A Noto Serif CJK collection is a different family and is rejected. Latin text and mathematics require the pinned **Latin Modern Roman**, **Latin Modern Mono**, and **Latin Modern Math** files. Liberation fonts are not substitutes. Running `bunchou` does not search TeX Live.

Noto and Latin Modern binaries are not stored in this repository (`fonts/*.otf` is gitignored). Noto is under [fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt). Latin Modern is under the GUST Font License.

## Build

Build from source when you need a local `bunchou` binary. You need Swift 6.0 or later. Release CI uses Swift 6.4.3 from `tools/install_release_swift.sh`. You also need FreeType and HarfBuzz. Linux CI installs `libfreetype-dev` and `libharfbuzz-dev`. macOS CI installs the Homebrew `freetype` and `harfbuzz` packages. Windows CI runs `tools/install_windows_font_libs.sh`, which installs FreeType and HarfBuzz with vcpkg.

Fetch the pinned fonts, then build:

```bash
tools/fetch_release_fonts.sh
swift build -c release
```

The binary is `.build/release/bunchou`. Typeset the first manuscript from the repository root:

```bash
.build/release/bunchou examples/first-manuscript.bch -o output/first-manuscript.pdf
```

On Windows the built binary is `.build/release/bunchou.exe`.

## Examples

From an unpacked release archive, use `bunchou` or `bunchou.exe` as in [Release archive](#release-archive). From a developer build, use `.build/release/bunchou`.

```bash
.build/release/bunchou examples/first-manuscript.bch -o output/first-manuscript.pdf
```

List specimen: [coverage-lists.bch](examples/coverage-lists.bch).

```bash
bunchou examples/coverage-lists.bch --style-path examples/styles -o output/coverage-lists.pdf
```

This file is the documentation hub. Open the index that matches the question; the full tables stay in those indexes.

| If you want to… | Open |
| --- | --- |
| Typeset a manuscript for a task, class, or verification command | [Examples index](examples/README.md) |
| See page-one layout previews and gallery typeset commands | [Style gallery index](docs/gallery/README.md) |
| Find which manuscript covers a grammar, house-style, or pairwise feature | [Example coverage matrix](docs/example-coverage-matrix.md) |
| Look up manuscript syntax | [Authoring grammar](docs/authoring-grammar.md) |
| Look up document-class JSON fields | [Document class specification](docs/document-class-spec.md) |
| Look up closed typesetting operations and class parameters | [Composition operation specification](docs/composition-ops-spec.md) |
| Change the engine or run developer checks | [Developing notes](DEVELOPING.md) |

### Style gallery

Page-one previews. Commands, classes, and verification for each row are in [docs/gallery/README.md](docs/gallery/README.md).

| Preview | Axis | Manuscript | Class |
| --- | --- | --- | --- |
| [<img src="docs/gallery/paper-sample.png" alt="coverage-journal-tight" width="160" />](docs/gallery/paper-sample.png) | jlreq two-column tight | [coverage-journal-tight.bch](examples/coverage-journal-tight.bch) | [article-2col-tight.json](examples/styles/article-2col-tight.json) |
| [<img src="docs/gallery/article-2col-compact.png" alt="article-2col-compact" width="160" />](docs/gallery/article-2col-compact.png) | jlreq two-column compact | [article-2col-compact-repr.bch](examples/article-2col-compact-repr.bch) | [article-2col-compact.json](examples/styles/article-2col-compact.json) |
| [<img src="docs/gallery/english-western-2col.png" alt="english-western-2col" width="160" />](docs/gallery/english-western-2col.png) | Western `language: en` two-column | [english-paper-sample.bch](examples/english-paper-sample.bch) | [article-2col-tight.json](examples/styles/article-2col-tight.json) |
| [<img src="docs/gallery/article-sugaku-1col.png" alt="article-sugaku-1col" width="160" />](docs/gallery/article-sugaku-1col.png) | Horizontal one-column | [article-repr.bch](examples/article-repr.bch) | [article-sugaku.json](examples/styles/article-sugaku.json) |
| [<img src="docs/gallery/vertical-reference.png" alt="vertical-reference" width="160" />](docs/gallery/vertical-reference.png) | Vertical one-column | [vertical-reference-repr.bch](examples/vertical-reference-repr.bch) | [article-1col-vertical.json](examples/styles/article-1col-vertical.json) |
| [<img src="docs/gallery/journal-smoke.png" alt="journal-smoke" width="160" />](docs/gallery/journal-smoke.png) | Journal front matter, folio, running marks | [article-2col-tight-journal-smoke.bch](examples/article-2col-tight-journal-smoke.bch) | [article-2col-tight-journal.json](examples/styles/article-2col-tight-journal.json) |
| [<img src="docs/gallery/coverage-lists.png" alt="coverage-lists" width="160" />](docs/gallery/coverage-lists.png) | List specimen (tight two-column) | [coverage-lists.bch](examples/coverage-lists.bch) | [article-2col-tight.json](examples/styles/article-2col-tight.json) |

## Platform conformance

Official exit checks and extension points are in [docs/house-style-platform-plan.md](docs/house-style-platform-plan.md).

## Developing

Architecture, bundled classes, verification scripts, and measurement notes are in [DEVELOPING.md](DEVELOPING.md).

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Bunchou engine code is under the MIT License ([LICENSE](LICENSE)). Noto font files you supply are under the SIL Open Font License ([fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt)). Layout produced by Bunchou is yours; check your font licenses for embedding in PDFs.
