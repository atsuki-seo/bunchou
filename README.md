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

## Platform conformance

Bunchou ships a **typesetting pipeline** (manuscript + document class JSON → PDF). Official promises at green exit are:

- **Reference profiles** listed in [docs/house-style-execution-plan.json](docs/house-style-execution-plan.json) `product_goal.reference_profiles`, exercised by `tools/run_house_style_smoke.sh`
- **Platform closure** rows in the same file’s `platform_closure_ids`, gated by `./tools/house_style_execution_ctl.sh exit-check` (plan verify, `swift test`, math verify, reference smoke)
- **Extension points** for page furniture, folio, and running marks in [docs/page-band-spec.md](docs/page-band-spec.md)

See [docs/house-style-platform-plan.md](docs/house-style-platform-plan.md) for adding profiles and running the exit oracle.

## Developing

Architecture, bundled classes, verification scripts, and measurement notes are in [DEVELOPING.md](DEVELOPING.md).

## License

Noto font files you supply are under the SIL Open Font License ([fonts/LICENSE-OFL.txt](fonts/LICENSE-OFL.txt)). Layout produced by Bunchou is yours; check your font licenses for embedding in PDFs.