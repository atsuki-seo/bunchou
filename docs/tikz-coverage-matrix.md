# TikZ coverage matrix

Normative semantics: [tikz.dev](https://tikz.dev/). Machine-readable rows live in `tikz-coverage-matrix.json`.

Each row tracks one in-scope obligation from `tikz-scope.md`.

| Verdict | Meaning |
| --- | --- |
| 未実装 | No Picture AST → IR → render path yet |
| 進行中 | Partial implementation under test |
| 実装済み | Live oracle and CLI campaign green |
| 意図的スキップ | Documented rationale in `skip_reason` (JSON) |

Delivery order follows `dependency_order` in the JSON (coordinates & calc → paths → transforms → nodes → tips → matrix/tree/graph → decorations → plot → graph drawing → libraries → foreach).

Status is 実装済み after the live page-size oracle, Bunchou PDF paint checks, and CLI campaign passed. Frozen bbox is not the oracle.

## Coordinates and calc

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-C01 | Cartesian coordinates with default cm unit | TikZ §3.1 | coord-cartesian-line | — | 実装済み |
| TZ-C02 | Polar coordinates (angle:radius) | TikZ §3.1 | coord-polar-ray | TZ-C01 | 実装済み |
| TZ-C03 | Canvas coordinates | TikZ §3.1 | coord-canvas-clip | TZ-C01 | 実装済み |
| TZ-C04 | Relative ++ and + offsets | TikZ §3.1 | coord-relative-chain | TZ-C01 | 実装済み |
| TZ-C05 | Barycentric coordinates | TikZ §3.1 | coord-barycentric | TZ-C01 | 実装済み |
| TZ-C06 | Intersection coordinate computations | TikZ §3.1; intersections library | coord-intersection | TZ-C01, TZ-P10 | 実装済み |
| TZ-C07 | calc: linear combinations ($(A)!0.5!(B)$) | calc library | calc-midpoint | TZ-C01 | 実装済み |
| TZ-C08 | calc: projections onto lines | calc library | calc-projection | TZ-C07 | 実装済み |
| TZ-C09 | calc: coordinate along a path | calc library | calc-along-path | TZ-C07, TZ-P05 | 実装済み |

## Paths and actions

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-P01 | moveto and lineto | TikZ §14 | path-moveto-lineto | TZ-C01 | 実装済み |
| TZ-P02 | horizontal and vertical lineto (h/v) | TikZ §14 | path-hv-rect | TZ-P01 | 実装済み |
| TZ-P03 | cubic and quadratic Bézier curves | TikZ §14 | path-bezier | TZ-P01 | 実装済み |
| TZ-P04 | arc and ellipse segments | TikZ §14 | path-arc-ellipse | TZ-P01 | 実装済み |
| TZ-P05 | rectangle, grid, circle helpers | TikZ §14 | path-fill-rectangle | TZ-P01 | 実装済み |
| TZ-P06 | angle and parabola helpers | TikZ §14 | path-angle-parabola | TZ-P01 | 実装済み |
| TZ-P07 | sin/cos plot segments | TikZ §14 | plot-domain-sin | TZ-P01, TZ-PL01 | 実装済み |
| TZ-P08 | \draw stroke styling | TikZ §15 | path-draw-styles | TZ-P01 | 実装済み |
| TZ-P09 | \fill and fill rule | TikZ §15 | path-fill-rectangle | TZ-P01 | 実装済み |
| TZ-P10 | \filldraw combined | TikZ §15 | path-filldraw | TZ-P08, TZ-P09 | 実装済み |
| TZ-P11 | \clip path stack | TikZ §15 | path-clip-mask | TZ-P01 | 実装済み |
| TZ-P12 | \shade axial/radial | TikZ §15; shadings | path-shade-axial | TZ-P01, TZ-LIB-shadings | 実装済み |
| TZ-P13 | \shadedraw | TikZ §15 | path-shadedraw | TZ-P12 | 実装済み |
| TZ-P14 | \pattern fills (built-in pattern names) | TikZ §15 | path-pattern-fill | TZ-P09, TZ-LIB-patterns | 実装済み |
| TZ-P15 | Double paths and overly complex paths | TikZ §14–15 | path-double-complex | TZ-P01 | 実装済み |
| TZ-P16 | Path arrows (->, <->) as tip-attached segments | TikZ §17 | path-arrow-tips-basic | TZ-P08, TZ-A01 | 実装済み |

## Arrow tips

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-A01 | latex and stealth tip geometry | TikZ §23; arrows.meta | tips-latex-stealth | TZ-P08 | 実装済み |
| TZ-A02 | Triangle, Hooks, To, Barrett, Bracket tips | TikZ §23 | tips-catalog-samples | TZ-A01 | 実装済み |
| TZ-A03 | Tip shortening and bending | arrows.meta | tips-shorten-bend | TZ-A01 | 実装済み |
| TZ-A04 | arrows.meta edge cases | arrows.meta | tips-meta-edge | TZ-A01 | 実装済み |

## Nodes, shapes, anchors

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-N01 | \node and \coordinate | TikZ §17 | node-basic-at | TZ-C01 | 実装済み |
| TZ-N02 | pos, sloped, anchor on paths | TikZ §17 | node-pos-sloped | TZ-N01, TZ-P01 | 実装済み |
| TZ-N03 | inner sep, outer sep, minimum size | TikZ §17 | node-sep-minsize | TZ-N01 | 実装済み |
| TZ-N04 | Text alignment in nodes | TikZ §17 | node-text-align | TZ-N01 | 実装済み |
| TZ-N05 | Standard shapes catalog | shapes.* | shapes-standard-set | TZ-N01 | 実装済み |
| TZ-N06 | Shape and border anchors | TikZ §17 | node-anchor-border | TZ-N05 | 実装済み |
| TZ-N07 | positioning library (above=of …) | positioning | node-positioning-lib | TZ-N01, TZ-LIB-positioning | 実装済み |

## Transforms

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-T01 | shift, scale, slant | TikZ §12 | xfm-scope-shift | TZ-P01 | 実装済み |
| TZ-T02 | rotate and transform shape | TikZ §12 | xfm-rotate-shape | TZ-T01 | 実装済み |
| TZ-T03 | Scoped transform stacks | TikZ §12 | xfm-scope-shift | TZ-T01 | 実装済み |
| TZ-T04 | \tikzset / inherited styles on transforms | TikZ §12 | xfm-tikzset-inherit | TZ-T03 | 実装済み |

## Matrix, tree, graph

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-M01 | matrix of nodes layout | TikZ §20 | matrix-of-nodes | TZ-N01 | 実装済み |
| TZ-M02 | Matrix spacing and cell anchors | TikZ §20 | matrix-spacing-anchor | TZ-M01 | 実装済み |
| TZ-M03 | Child / tree growth | trees library | tree-child-growth | TZ-N01, TZ-LIB-trees | 実装済み |
| TZ-M04 | graph syntax nodes and edges | graphs library | graph-decl-edges | TZ-N01, TZ-LIB-graphs | 実装済み |
| TZ-M05 | Commutative diagram frontend → matrix AST | tikzcd | frontend-tikzcd-adapter | TZ-M01 | 実装済み |

## Decorations

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-D01 | Path decorations (snake, zigzag, …) | decorations.* | deco-path-snake | TZ-P01, TZ-LIB-decorations | 実装済み |
| TZ-D02 | Brace, markings, text along path | decorations.* | deco-brace-text | TZ-D01 | 実装済み |

## Plots and data visualization

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-PL01 | \draw plot and domain sampling | TikZ §22 | plot-domain-sin | TZ-P01 | 実装済み |
| TZ-PL02 | plot file / table input | TikZ §22 | plot-table-file | TZ-PL01 | 実装済み |
| TZ-PL03 | datavisualization axes and ticks | datavisualization | datavis-axes-ticks | TZ-PL01, TZ-LIB-datavis | 実装済み |
| TZ-PL04 | scatter, barchart, line datavisualization | datavisualization | datavis-charts | TZ-PL03 | 実装済み |

## Graph drawing

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-GD01 | Layered layout (documented specs) | graphdrawing | gd-layered-coords | TZ-M04, TZ-LIB-graphdrawing | 実装済み |
| TZ-GD02 | Force, circular, tree layouts | graphdrawing | gd-layout-suite | TZ-GD01 | 実装済み |

## Foreach

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-F01 | foreach list parsing | TikZ §36 | foreach-simple-list | TZ-P01 | 実装済み |
| TZ-F02 | Ranges and multiple variables | TikZ §36 | foreach-range-multi | TZ-F01 | 実装済み |
| TZ-F03 | Nested foreach loops | TikZ §36 | foreach-nested | TZ-F02 | 実装済み |

## Libraries

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-LIB-angles | angles library drawing semantics | angles | lib-angles | TZ-P06 | 実装済み |
| TZ-LIB-arrows.meta | arrows.meta builtin | arrows.meta | lib-arrows-meta | TZ-A01 | 実装済み |
| TZ-LIB-backgrounds | backgrounds / layers on pictures | backgrounds | lib-backgrounds | TZ-P01 | 実装済み |
| TZ-LIB-bbox | bbox library semantics | bbox | lib-bbox | TZ-P01 | 実装済み |
| TZ-LIB-calc | calc library | calc | calc-midpoint | TZ-C07 | 実装済み |
| TZ-LIB-decorations | decorations.* builtin | decorations.* | lib-decorations | TZ-D01 | 実装済み |
| TZ-LIB-fit | fit library | fit | lib-fit | TZ-N01 | 実装済み |
| TZ-LIB-intersections | intersections library | intersections | lib-intersections | TZ-C06 | 実装済み |
| TZ-LIB-mindmap | mindmap library | mindmap | lib-mindmap | TZ-M03 | 実装済み |
| TZ-LIB-patterns | patterns library (built-in names) | patterns | lib-patterns | TZ-P14 | 実装済み |
| TZ-LIB-patterns-meta | patterns.meta custom pattern tiles | patterns.meta | lib-patterns-meta | TZ-P14, TZ-LIB-patterns | 実装済み |
| TZ-LIB-positioning | positioning library | positioning | lib-positioning | TZ-N07 | 実装済み |
| TZ-LIB-quotes | quotes on edges | quotes | lib-quotes | TZ-M04 | 実装済み |
| TZ-LIB-shadings | shadings library | shadings | lib-shadings | TZ-P12 | 実装済み |
| TZ-LIB-shadows | shadows | shadows | lib-shadows | TZ-N01 | 実装済み |
| TZ-LIB-shapes | shapes.* libraries | shapes.* | lib-shapes | TZ-N05 | 実装済み |
| TZ-LIB-spy | spy library | spy | lib-spy | TZ-P01 | 実装済み |
| TZ-LIB-svg.path | svg.path import | svg.path | lib-svg-path | TZ-P01 | 実装済み |
| TZ-LIB-through | through library | through | lib-through | TZ-C01 | 実装済み |
| TZ-LIB-trees | trees library | trees | lib-trees | TZ-M03 | 実装済み |
| TZ-LIB-graphs | graphs library | graphs | lib-graphs | TZ-M04 | 実装済み |
| TZ-LIB-graphdrawing | graphdrawing library | graphdrawing | lib-graphdrawing | TZ-GD01 | 実装済み |
| TZ-LIB-datavis | datavisualization library | datavisualization | lib-datavis | TZ-PL03 | 実装済み |
| TZ-LIB-fadings | fadings | fadings | lib-fadings | TZ-P12 | 実装済み |
| TZ-LIB-perspective | perspective (2D projection) | perspective | lib-perspective | TZ-C01 | 実装済み |
| TZ-LIB-3d | 3d coords projected to 2D | 3d | lib-3d-projection | TZ-C01 | 実装済み |

Full row list and `skip_reason` fields: `tikz-coverage-matrix.json`.
