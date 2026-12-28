<p align="center">
  <img src="docs/bunchou-icon.png" alt="Bunchou" width="128" height="128" />
</p>

<h1 align="center">Bunchou</h1>

<p align="center">Swift engine for horizontal Japanese typesetting — manuscript in, PDF out.</p>

## Fonts

Place `NotoSerifJP-Regular.otf` and `NotoSansJP-Regular.otf` in `fonts/`, or pass `--font` for the Japanese serif. Latin Modern and Latin Modern Math come from a TeX Live installation. The Noto files are not stored in this repository; when you add them, their license is [fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt).

## Build

```bash
swift build -c release
```

## Examples

Quick start:

```bash
.build/release/bunchou examples/paper-sample.bch --style-path examples/styles -o output/paper-sample.pdf
```

Task-oriented manuscripts, matching document classes, typeset commands, and optional verification steps are indexed in [examples/README.md](examples/README.md). Manuscript syntax and document-class JSON are defined in [docs/document-class-spec.md](docs/document-class-spec.md).

## Developing

Architecture, bundled classes, verification scripts, and measurement notes are in [DEVELOPING.md](DEVELOPING.md).

## License

Noto font files you supply are under the SIL Open Font License ([fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt)). Layout produced by Bunchou is yours; check your font licenses for embedding in PDFs.