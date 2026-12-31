# TikZ figure language scope in Bunchou

Normative semantics: PGF/TikZ (Manual for Package pgf, TikZ and PGF layers). Bunchou implements **semantic compatibility** with the drawing semantics in that manual. It does **not** guarantee **source-level** compatibility with passing `\begin{tikzpicture}...\end{tikzpicture}` through `pdflatex` / `lualatex`, and it does **not** implement the TeX macro layer, package loader, or catcode-driven parser that LaTeX uses to build those semantics.

## Goal

Figures should be first-class structured content, analogous to tables.

| Concern | Tables (today) | Figures (target) |
|--------|----------------|------------------|
| Authoring | `::: table`, pipe tables | `::: figure`, inline `picture` / `diagram` |
| Document model | `TableBlock` (columns, cells, rules) | `PictureBlock` (picture-language tree) |
| Layout IR | grid, `PlacedRule`, cell boxes | drawing IR → margin box on the page |
| Raster fallback | — | `path` on `FigureBlock` (unchanged) |

TeX compatibility is **not** a goal. Authors may use TikZ-shaped syntax or a native Bunchou surface as long as it lowers to the same picture tree. Output must match TikZ semantics for everything in scope, not `\input` another engine.

## Pipeline

```
Authoring  →  parse  →  Picture AST  →  lower  →  Drawing IR  →  layout  →  Placed glyphs & rules
```

### Picture AST (picture language)

A tree of TikZ-level constructs: scopes, paths with actions, nodes, pics, matrices, plots, graph specs, decorations, and `foreach` expansions. This is **not** a token stream of TeX macros. It is the data structure an ideal TikZ frontend would build after macro expansion.

Shared use:

- Top-level `::: figure` with `picture:` / `source:` (vector).
- Display math `diagram` / `tikzcd` (commutative frontend, see below).
- Future inline figures in running text.

### Drawing IR

Device-neutral drawing primitives the typesetter paints into PDF (or any backend):

| IR kind | Role |
|---------|------|
| `path` | Subpaths, line/cubic/quadratic/arc segments, close |
| `stroke` | line width, dash, cap, join, miter, opacity |
| `fill` | fill rule, color, pattern |
| `shade` | axial/radial/function shading |
| `clip` | clip path stack |
| `node` | box anchor, text or math content, outer sep, shape path |
| `transform` | canvas and object transforms (matrix stack) |
| `layer` | background/foreground ordering where TikZ defines layers |

Lowering from Picture AST to Drawing IR is pure: no page placement, only coordinates in picture units (default cm, configurable like TikZ).

### Layout box

The IR’s bounding box becomes a **box** in the paragraph grid (same contract as a display-math or diagram box today): width, height, depth, optional `span` across both columns. Caption side comes from the class `floats.figureCaption` record. Journal classes put the caption under the figure.

## In scope (TikZ semantics)

Coverage means: for each feature, Bunchou accepts authoring that maps to the construct, builds the Picture AST, lowers to Drawing IR, and renders with TikZ-equivalent geometry and styling. Omissions must be documented as deliberate with a reason.

### Coordinates and `calc`

- Coordinate systems: Cartesian, polar, canvas, relative `++` / `+`, barycentric, intersection computations.
- The `calc` library: linear combinations, projections, coordinate calculations along paths.

### Paths and path actions

- Path syntax: moveto, lineto, h/v, curves, arcs, ellipses, rectangles, grids, angles, parabolas, sin/cos, plot-built segments.
- Actions: `\path`, `\draw`, `\fill`, `\filldraw`, `\clip`, `\shade`, `\shadedraw`, `\pattern`, `\fillpattern`, double and overly complex paths as in manual.
- Arrows on paths: `->`, `<->`, stealth, latex, etc. as **arrow tips** (see below), not as separate ad hoc diagram arrows.

### Arrow tips

- Tip kinds defined in TikZ (LaTeX, Stealth, Triangle, Hooks, To, Barrett, Bracket, …).
- Tip geometry, shortening, bending, `arrows.meta` edge cases mirrored from the manual.

### Nodes, anchors, and shapes

- `\node`, `\coordinate`, `at`, `pos`, `sloped`, `anchor`, `inner sep`, `outer sep`, `minimum size`, text alignment.
- Standard shapes: rectangle, circle, ellipse, diamond, star, regular polygon, trapezium, semicircle, strike-through, …
- Shape anchors and border anchors, positioning relative to other nodes (`positioning` library semantics).

### Transformations

- shifts, scales, x/y/z slant, rotations, `transform shape`, `reset transform`.
- Scoped transform stacks and `\tikzset` / style-inherited transforms.

### Matrix, tree, and graph (TikZ frontends)

- **`matrix`**: rows/columns, `matrix of nodes`, spacing, anchors, cells as nodes.
- **`child` / trees**: growth directions, sibling distance, level distance.
- **`graph`**: graph syntax, nodes and edges declarations (TikZ graph library).

Commutative diagrams (`diagram`, `tikzcd`, and figure `diagram:`) remain a **frontend** that expands to **matrix of nodes** plus paths and arrow tips, not a separate legacy grid IR. Today’s `DiagramSpec` (row/column cells and grid `(r,c)` paths) is an implementation snapshot; the target is matrix-of-nodes Picture AST with the same author-facing surface where possible.

### Plot and data visualization

- Coordinate plots: `\draw plot`, `plot[domain=…]`, function plots, `plot table {…}` and `plot file {…}` (file paths resolve via `PicturePlotResources.dataRoot`, then the manuscript directory).
- `\tikzset{name/.style={…}}` with path style inheritance by name (subset: dashed, arrows, double).
- Node shapes `diamond`, `star` (shapes.geometric subset); `drop shadow` as offset fill.
- `arrows.meta` tip syntax `-{Tip[scale=…]}` on paths.
- `double` / `double distance` on paths (parallel offset strokes for bbox).
- `datavisualization` library: axes, ticks, legends, scatter/barchart/line plots as defined in the manual.

### Decorations

- Path decorations: snakes, zigzag, random steps, brace, markings, text along path, …
- Decoration hooks on paths and shapes.

### Graph drawing (Lua-driven in TikZ)

- Layout algorithms exposed by TikZ graph drawing: layered, force, circular, trees, …
- Bunchou may implement layouts natively; behavior must match TikZ’s documented layout results for the same graph specs, without requiring LuaTeX in the pipeline.

### TikZ libraries (figure-relevant)

Libraries from the manual that affect drawing, not TeX-only packaging:

`angles`, `arrows.meta`, `backgrounds`, `bbox`, `calc`, `decorations.*`, `fit`, `intersections`, `mindmap`, `patterns`, `patterns.meta`, `positioning`, `quotes`, `shadings`, `shadows`, `shapes.*`, `spy`, `svg.path`, `through`, `trees`, `graphs`, `graphdrawing`, `datavisualization`, `fadings`, `perspective`, `3d` (canvas is 2D output; 3d coords project to 2D as TikZ does), and other drawing libraries listed in the manual’s catalog.

### `foreach`

- `\foreach` with list parsing, ranges, and multiple variables, including nested loops, as TikZ defines them for picture construction.

## Out of scope

| Item | Reason |
|------|--------|
| TeX macro interpreter for `\begin{tikzpicture}…` | Expand into Picture AST via a dedicated parser, not `\def` / catcodes / `\csname` |
| Loading arbitrary `.sty` / `\usetikzlibrary` from TeX Live | Libraries are **builtin** implementations of the manual’s semantics |
| PGF “system layer” `\pgfsys` driver selection | Single backend (Bunchou PDF pipeline) |
| TikZ externalization, `-shell-escape`, `\write18` | Build integration is internal |
| Matching undocumented LaTeX package interactions | Only PGF/TikZ manual semantics |

Syntax that looks like TeX (backslashes, braces) is allowed as **authoring sugar** when the parser maps it directly to Picture AST nodes without executing TeX.

## Authoring surfaces (Bunchou manuscript)

| Surface | Content |
|---------|---------|
| `::: figure` + `path:` | Raster image (current behavior) |
| `::: figure` + `diagram:` / `source:` / `picture:` | Vector picture language (target: full Picture AST) |
| `\begin{diagram}` / `tikzcd` in math | Commutative frontend → matrix of nodes |
| `notes.figure` | `diagramEnvironment`, `wrapBareSource` (policy for bare diagram bodies) |

## Implementation baseline (2025-12)

| Area | Status |
|------|--------|
| Raster figures | Shipped (`FigureBlock.path`) |
| Commutative diagrams | **Done:** `DiagramSpec` → `DiagramAdapter` → matrix-of-nodes Picture AST; `MathLayout.layoutDiagram` uses `PictureLower` / `PicturePaint` only (no separate grid IR) |
| Picture AST + Drawing IR | **Started** (`Sources/BunchouCore/Picture/`); parse/lowers Cartesian `\draw` segment chains; flat `DrawingCommand` stream |
| Coverage tracking | `docs/tikz-coverage-matrix.{md,json}`; corpus `fixtures/tikz-corpus/`; verify `tools/run_tikz_verify.sh` |
| Figure `picture:` field | `FigureBlock.pictureSource` parsed; basic `\draw` polylines paint via `PicturePaint` → `paintMath` |
| Full TikZ scope above | CLI PDF drawing semantics are the primary oracle. LuaLaTeX standalone page size is secondary. Corpus **82** live matrix rows. Graph drawing uses the same 0.20 cm band for the secondary page-size lane. |

New figure work should extend Picture AST and Drawing IR, not add special-case grid types beside the commutative frontend’s lowering path.

## Deliberate omissions (coverage matrix)

**Historical skip bundles and promotion gates:** [tikz-intentional-skips.md](tikz-intentional-skips.md) · [tikz-intentional-skips.ja.md](tikz-intentional-skips.ja.md)

As of 2026-12, `docs/tikz-coverage-matrix.json` has **no** 意図的スキップ rows. The table below records past deferrals and the implemented bounds still noted in row text:

| Area | Why skipped now |
|------|-----------------|
| ~~`datavisualization` (PL03–04, LIB-datavis)~~ | **Done:** `\datavisualization` subset (scientific axes, scatter/line/bar, TeX table data). |
| ~~`graphdrawing` / `graphs` / `trees` (GD*, M03–04, LIB-*)~~ | **Done:** `\graph` chain/layered/necklace layouts, `\tree` / `child` / `\mindmap` frontends, quotes-on-edge subset. Native layout (no LuaTeX). |
| ~~`decorations.*` (D01–02, LIB-decorations)~~ | **Done:** `decorate` / `decoration={…}` on paths; snake, zigzag, brace (path morphing/replacing subset); path nodes `above=<dim>`. |
| ~~`patterns.meta` (TZ-LIB-patterns-meta)~~ | **Done:** catalog names + declare name → builtin tiling; not arbitrary `code={…}` tile DSL. |
| ~~through (LIB-through)~~ | **Done:** `circle through={(coord)}` sets circle minimum size so the rim passes through the named coordinate. Corpus `lib-through` draws a 2.236 cm circle around `(1,1)` through `(2,1.5)`. |
| ~~`positioning` (N07, LIB-positioning)~~ | **Done:** `above` / `below` / `left` / `right` / diagonal `=of` with default `node distance` (1cm). N07 stacks two 1 cm nodes with a 1 cm gap. |
| ~~`tikzset` inheritance (T04)~~ | **Done:** `\tikzset{name/.style={...}}` applies named keys such as `dashed` to later paths. |
| **backgrounds** | `on background` / `on foreground` layer scopes; background geometry omitted from picture bounding box (matches TikZ overlay). |
| **bbox** | `local bounding box=<name>` on scopes registers a fit hull for `fit=(name)`. |
| **spy** | `\spy on <coord> in node at <coord>` with magnification/size; lens outline in bbox. |
| **svg.path** | `\draw[scale=<dim>] svg "<path>"` — M/L/H/V/Z subset; numbers map via `scale` to cm. |
| Misc libraries (perspective, 3d, mindmap) | See per-row `skip_reason` in matrix JSON |
| arrows.meta DSL edge cases (A04) | Tip bending/quick options; builtin tip geometry via A01–A03 |

Promoting a skipped row requires Picture AST + lowering + corpus (or scope amendment) and clearing `skip_reason`.

### Sprint 1 bundle A+B addendum (2025-12)

Paint and coordinate bundles shipped in `DrawingCommand.shadePath` / `patternFill` with PDF axial/radial shadings and tiling patterns (`BunchouPDF/PDFWriter`). Lowering uses a **2-pass** `PictureBuildContext` (register named coords, node boxes, named paths, then emit). Intersections: line/line and line/circle exact; circle segments on `name path`; other curves flattened for intersection only. **Not implemented:** `shading=function`, arbitrary multi-stop gradients, fit non-rectangular hulls, intersection `sort by` / three-or-more paths.

**patterns.meta Hatch and Lines (TZ-LIB-patterns-meta):** `\pattern[pattern={Hatch|Lines}[keys], …]` lowers to **PatternTile** IR (BBox, steps, shift→rotate matrix, strokes) with `pattern color=` as ink; built-in `Hatch` / `Lines` follow `pgflibrarypatterns.meta.code.tex`. TikZ `patterns` library names (`north east lines`, `dots`, `grid`) use separate fixed tiles. User `code={…}` is not implemented. See [tikz-patterns-meta-followup.md](tikz-patterns-meta-followup.md).

**Fadings, built-in names (TZ-LIB-fadings):** `\usetikzlibrary{fadings}` is a no-op. `\fill[…, path fading=<name>]` supports built-in names (`north`, `south`, `east`, `west`, `fade out`, `fade in`, `fade up`, `fade down`, `fade left`, `fade right`) plus optional fill color keys (`red`, etc.). Lowering emits `fadeFill` (solid fill + luminosity soft mask in PDF). `\tikzfading` custom definitions are not implemented.

**Double paths (TZ-P15):** `\draw[double]` and `double distance=<dim>` emit two parallel offset polylines (default distance `2×` the corpus stroke width `0.04 cm`). Bbox includes stroke half-width padding; ink-box parity with pdfLaTeX is within corpus tolerance but not pixel-identical at corners.

**Plot file/table (TZ-PL02):** `plot file {path}` and `plot[table] { … }` ingest whitespace-separated `x y` rows (path relative to the picture resource root in corpus/tests). PGF column/index options and pgfplots table formats are not implemented.

**Canvas / barycentric:** `(canvas cs:x=…,y=…)` maps `x`/`y` to centimeters on the default picture axes (no `current bounding box` origin shift). `(barycentric cs:A=w,…)` uses the named-coordinate registry and normalizes weights. Coordinate-only `\coordinate` nodes do not expand the lowered bbox (TikZ-compatible).

**Angle / parabola:** `parabola` and `parabola bend` expand to quadratic Béziers (PGF default control for plain `parabola`). `\pic {angle = A--B--C}` with `angle radius` draws a circular arc at vertex `B` between legs to `A` and `C` when `draw` is set; other pic keys remain unsupported.

## Change policy

When a TikZ manual construct is ambiguous, prefer the manual’s examples and layering (frontends → TikZ → PGF) over LaTeX forum folklore. When Bunchou intentionally differs, record the construct and rationale in a short addendum under **Implementation baseline**.