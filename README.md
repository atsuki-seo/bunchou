<p align="center">
  <img src="docs/bunchou-icon.png" alt="Bunchou" width="128" height="128" />
</p>

<h1 align="center">Bunchou</h1>

<p align="center">Typesetting engine for Bunchou manuscripts. Manuscript in, PDF out.</p>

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
./bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf
```

On Windows:

```powershell
.\bunchou.exe examples\coverage-journal-tight.bch --style-path examples\styles -o output\coverage-journal-tight.pdf
```

The archive already contains the native `bunchou` binary, the pinned Noto JP and Latin Modern fonts, this manuscript, `examples/styles`, and `examples/figures/decay.pdf`. Running that command does not need Swift, Python, TeX Live, Ghostscript, `pdfinfo`, or `sha256sum`.

## Fonts

A developer checkout places the pinned Noto JP and Latin Modern OTFs into `fonts/`:

```bash
tools/fetch_release_fonts.sh
```

The script writes `fonts/` by default. Pass a directory to write the same files somewhere else, for example when packing a release archive. The locator reads `fonts/` beside the manuscript, the current directory, or the `bunchou` binary. The script skips a file whose SHA-256 already matches the pin. If TeX Live or TinyTeX already has an unmodified Latin Modern file with that pin, the script copies it. Otherwise it downloads the files.

The Japanese serif face must be the pinned **Noto Serif JP** file. A Noto Serif CJK collection is a different family and is rejected. Latin text and mathematics require the pinned **Latin Modern Roman**, **Latin Modern Mono**, and **Latin Modern Math** files. Liberation fonts are not substitutes. Running `bunchou` does not search TeX Live.

Noto and Latin Modern binaries are not stored in this repository (`fonts/*.otf` is gitignored). Noto is under [fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt). Latin Modern is under the GUST Font License.

## Build

```bash
swift build -c release
```

## Examples

Quick start from a developer build:

```bash
.build/release/bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf
```

List specimen: [coverage-lists.bch](examples/coverage-lists.bch).

```bash
.build/release/bunchou examples/coverage-lists.bch --style-path examples/styles -o output/coverage-lists.pdf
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

## License

Bunchou engine code is under the MIT License ([LICENSE](LICENSE)). Noto font files you supply are under the SIL Open Font License ([fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt)). Layout produced by Bunchou is yours; check your font licenses for embedding in PDFs.
