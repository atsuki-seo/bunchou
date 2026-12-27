# TikZ figure language scope in Bunchou

Normative semantics: PGF/TikZ (Manual for Package pgf, TikZ and PGF layers). Bunchou implements the **drawing semantics** described there. It does **not** implement the TeX macro layer, package loader, or catcode-driven parser that LaTeX uses to build those semantics.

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

The IR’s bounding box becomes a **box** in the paragraph grid (same contract as a display-math or diagram box today): width, height, depth, optional `span` across both columns. Caption placement stays under the figure per house style.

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

- Coordinate plots: `\draw plot`, `plot[domain=…]`, function plots, file/plot table input.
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
| Full TikZ scope above | **Matrix closed:** every `docs/tikz-coverage-matrix.json` row is 実装済み (corpus-backed where applicable) or 意図的スキップ with `skip_reason`. Corpus **35** cases. Sloped path labels / border anchors beyond compass: see row notes. |

New figure work should extend Picture AST and Drawing IR, not add special-case grid types beside the commutative frontend’s lowering path.

## Deliberate omissions (coverage matrix v1)

Rows marked **意図的スキップ** in `docs/tikz-coverage-matrix.json` are out of scope for the current Picture pipeline unless a row is later promoted to 実装済み. Grouped rationale:

| Area | Why skipped now |
|------|-----------------|
| `datavisualization` (PL03–04, LIB-datavis) | Separate high-level chart frontend; not required for matrix/tikzcd path figures |
| `graphdrawing` / `graphs` / `trees` (GD*, M03–04, LIB-*) | Declarative graph/tree syntax and layout engines not in Picture parser yet |
| `decorations.*` (D01–02, LIB-decorations) | Path decoration expansion and markings not sampled into IR |
| Shade / pattern / fadings (P12–14, LIB-shadings, patterns, fadings) | PDF gradient/pattern paint not wired in Drawing IR |
| Canvas / barycentric / intersections (C03, C05–06, LIB-intersections, through) | Named-coordinate and intersection resolver not implemented |
| `positioning` (N07, LIB-positioning) | Relative-node constraint layout deferred |
| `tikzset` inheritance (T04) | Global style keys not parsed; scoped transforms only |
| angle/parabola helpers (P06, LIB-angles) | Depends on angle helper paths |
| Misc libraries (backgrounds, bbox, fit, shadows, spy, svg.path, perspective, 3d, mindmap) | See per-row `skip_reason` in matrix JSON |
| arrows.meta DSL edge cases (A04) | Tip bending/quick options; builtin tip geometry via A01–A03 |

Promoting a skipped row requires Picture AST + lowering + corpus (or scope amendment) and clearing `skip_reason`.

## Change policy

When a TikZ manual construct is ambiguous, prefer the manual’s examples and layering (frontends → TikZ → PGF) over LaTeX forum folklore. When Bunchou intentionally differs, record the construct and rationale in a short addendum under **Implementation baseline**.