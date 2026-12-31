# `patterns.meta` (TZ-LIB-patterns-meta)

**Status:** matrix row **実装済み**. Built-in `Hatch` / `Lines` are in-tree. Arbitrary `code={…}` is tracked in [tikz-patterns-meta-execution-plan.json](tikz-patterns-meta-execution-plan.json).

## Implemented semantics (scope addendum)

- `\usetikzlibrary{patterns.meta}` is a no-op for loading; corpus uses it for parity with TeX.
- `\pattern[..., pattern={Name}[options], pattern color=…]` lowers to a **PatternTile** (BBox, XStep/YStep, tile matrix for xshift/yshift then angle, stroke program). Catalog: **`Hatch`** and **`Lines`** with `/pgf/pattern keys/` options `distance`, `angle`, `xshift`, `yshift`, `line width` (PGF defaults: `3pt`, `0`, `0pt`, `0pt`, `\pgflinewidth`).
- `pattern color=` supplies the uncolored stroke/fill ink (PDF PaintType 1 stream).
- TikZ `patterns` library names (`north east lines`, `dots`, `grid`) still parse and lower to fixed **PatternTile** prototypes (not the meta catalog).
- `\pgfdeclarepattern{… name=…}` / `\tikzdeclarepattern` register **`DeclaredPatternDefinition`** (catalog prototype name; defaults to `Lines`, `type=` in the body is not executed).

**Not implemented:** executable `code={…}` for user patterns, `type=colored`, full `*` meta catalog, PDF pattern deduplication.

## Gates

1. Picture AST (`PatternSpec`, `DeclarePatternSpec`, `PatternTile` / `PatternTileCatalog`)
2. Lowering (`emitPattern` → `patternFill(tile:)` + `PictureBuildContext.declaredPatterns`)
3. PDF Type 1 tiling from `PatternTile` (`BunchouPDF/PDFWriter`)
4. Corpus `lib-patterns-meta`, green `./tools/run_tikz_verify.sh`
5. Matrix `TZ-LIB-patterns-meta` → 実装済み, `skip_reason` null
6. This addendum + `docs/tikz-scope.md` sprint notes

## References

- Matrix: `docs/tikz-coverage-matrix.json` → `TZ-LIB-patterns-meta`
- Implementation: `Sources/BunchouCore/Picture/PicturePatternTile.swift`
- Paint: `DrawingCommand.patternFill`, `tools/verify_tikz_pdf_structure.py`
