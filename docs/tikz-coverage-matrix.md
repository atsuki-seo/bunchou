# TikZ coverage matrix

Normative semantics: [tikz.dev](https://tikz.dev/). Machine-readable rows live in `tikz-coverage-matrix.json`.

Each live row in `tikz-coverage-matrix.json` carries `spec_quote`, `manuscript`, `observation`, and `fail_if`. The SUT is `bunchou <manuscript> -o <pdf>`.

| Verdict | Meaning |
| --- | --- |
| 未実装 | No Picture AST → IR → render path yet |
| 進行中 | Partial implementation under test |
| 実装済み | CLI PDF semantic oracle green |
| 意図的スキップ | Documented rationale in `skip_reason` (JSON) |

Delivery order follows `dependency_order` in the JSON (coordinates & calc → paths → transforms → nodes → tips → matrix/tree/graph → decorations → plot → graph drawing → libraries → foreach).

Status is 実装済み after the CLI PDF semantic oracle passed. LuaLaTeX standalone page size is secondary. Image difference is not a primary oracle.

## Coordinates and calc

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-C01 | Cartesian coordinates with default cm unit | TikZ §13.2.1 Canvas, XYZ, and Polar Coordinate Systems | coord-cartesian-line | — | 実装済み |
| TZ-C02 | Polar coordinates (angle:radius) | TikZ §13.2.1 Canvas, XYZ, and Polar Coordinate Systems | coord-polar-ray | TZ-C01 | 実装済み |
| TZ-C03 | Canvas coordinates | TikZ §13.2.1 Canvas, XYZ, and Polar Coordinate Systems | coord-canvas-clip | TZ-C01 | 実装済み |
| TZ-C04 | Relative ++ and + offsets | TikZ §13.4.1 Specifying Relative Coordinates | coord-relative-chain | TZ-C01 | 実装済み |
| TZ-C05 | Barycentric coordinates | TikZ §13.2.2 Barycentric Systems | coord-barycentric | TZ-C01 | 実装済み |
| TZ-C06 | Intersection coordinate computations | TikZ §13.3.2 Intersections of Arbitrary Paths | coord-intersection | TZ-C01, TZ-P10 | 実装済み |
| TZ-C07 | calc: linear combinations ($(A)!0.5!(B)$) | TikZ §13.5.3 The Syntax of Partway Modifiers | calc-midpoint | TZ-C01 | 実装済み |
| TZ-C08 | calc: projections onto lines | TikZ §13.5.5 The Syntax of Projection Modifiers | calc-projection | TZ-C07 | 実装済み |
| TZ-C09 | calc: coordinate along a path | TikZ §17.8 Placing Nodes on a Line or Curve Explicitly | calc-along-path | TZ-C07, TZ-P05 | 実装済み |

## Paths and actions

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-P01 | moveto and lineto | TikZ §14.1 The Move-To Operation; §14.2.1 Straight Lines | path-moveto-lineto | TZ-C01 | 実装済み |
| TZ-P02 | horizontal and vertical lineto (h/v) | TikZ §14.2.2 Horizontal and Vertical Lines | path-hv-rect | TZ-P01 | 実装済み |
| TZ-P03 | cubic Bézier curves | TikZ §14.3 The Curve-To Operation | path-bezier | TZ-P01 | 実装済み |
| TZ-P04 | arc and ellipse segments | TikZ §14.7 The Arc Operation | path-arc-ellipse | TZ-P01 | 実装済み |
| TZ-P05 | rectangle, grid, circle helpers | TikZ §14.4 The Rectangle Operation; §14.6 The Circle and Ellipse Operations; §14.8 The Grid Operation | path-fill-rectangle | TZ-P01 | 実装済み |
| TZ-P06 | angle and parabola helpers | TikZ §14.9 The Parabola Operation; Angle Library §41 | path-angle-parabola | TZ-P01 | 実装済み |
| TZ-P07 | sin/cos plot segments | TikZ §14.12 The Plot Operation; §22.5 Plotting a Function | plot-domain-sin | TZ-P01, TZ-PL01 | 実装済み |
| TZ-P08 | \draw stroke styling | TikZ §15.3 Drawing a Path; §15.3.2 Graphic Parameters: Dash Pattern | path-draw-styles | TZ-P01 | 実装済み |
| TZ-P09 | \fill and fill rule | TikZ §15.5 Filling a Path; §15.5.2 Graphic Parameters: Interior Rules | path-fill-rectangle | TZ-P01 | 実装済み |
| TZ-P10 | \filldraw combined | TikZ §15.1 Overview; §15.5 Filling a Path | path-filldraw | TZ-P08, TZ-P09 | 実装済み |
| TZ-P11 | \clip path stack | TikZ §15.9 Clipping and Fading (Soft Clipping) | path-clip-mask | TZ-P01 | 実装済み |
| TZ-P12 | \shade axial/radial | TikZ §15.7 Shading a Path; Shadings Library §69 | path-shade-axial | TZ-P01, TZ-LIB-shadings | 実装済み |
| TZ-P13 | \shadedraw | TikZ §15.7 Shading a Path | path-shadedraw | TZ-P12 | 実装済み |
| TZ-P14 | \pattern fills (built-in pattern names) | TikZ §15.5.1 Graphic Parameters: Fill Pattern; Pattern Library §62 | path-pattern-fill | TZ-P09, TZ-LIB-patterns | 実装済み |
| TZ-P15 | Double paths and overly complex paths | TikZ §15.3.4 Graphic Parameters: Double Lines and Bordered Lines | path-double-complex | TZ-P01 | 実装済み |
| TZ-P16 | Path arrows (->, <->) as tip-attached segments | TikZ §15.4 Adding Arrow Tips to a Path; §16.2 Where and When Arrow Tips Are Placed | path-arrow-tips-basic | TZ-P08, TZ-A01 | 実装済み |

## Arrow tips

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-A01 | latex and stealth tip geometry | TikZ §16.5.3 Geometric Arrow Tips | tips-latex-stealth | TZ-P08 | 実装済み |
| TZ-A02 | Hooks and Bracket tips | TikZ §16.5 Reference: Arrow Tips | tips-catalog-samples | TZ-A01 | 実装済み |
| TZ-A03 | Tip shortening and bending | TikZ §16.4.3 Specifying the Line End; §16.3.8 Bending and Flexing | tips-shorten-bend | TZ-A01 | 実装済み |
| TZ-A04 | arrows.meta edge cases | TikZ §16.4 Arrow Tip Specifications; §16.3.2 Scaling | tips-meta-edge | TZ-A01 | 実装済み |

## Nodes, shapes, anchors

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-N01 | \node and \coordinate | TikZ §17.2.1 Syntax of the Node Command | node-basic-at | TZ-C01 | 実装済み |
| TZ-N02 | pos, sloped, anchor on paths | TikZ §17.8 Placing Nodes on a Line or Curve Explicitly | node-pos-sloped | TZ-N01, TZ-P01 | 実装済み |
| TZ-N03 | inner sep, outer sep, minimum size | TikZ §17.2.3 Common Options: Separations, Margins, Padding and Border Rotation | node-sep-minsize | TZ-N01 | 実装済み |
| TZ-N04 | Text alignment in nodes | TikZ §17.4.3 Text Parameters: Alignment and Width for Multi-Line Text | node-text-align | TZ-N01 | 実装済み |
| TZ-N05 | Standard shapes catalog | TikZ §17.2.2 Predefined Shapes | shapes-standard-set | TZ-N01 | 実装済み |
| TZ-N06 | Shape and border anchors | TikZ §17.5.1 Positioning Nodes Using Anchors; §17.11 Connecting Nodes: Using Nodes as Coordinates | node-anchor-border | TZ-N05 | 実装済み |
| TZ-N07 | positioning library (above=of …) | TikZ §17.5.3 Advanced Placement Options | node-positioning-lib | TZ-N01, TZ-LIB-positioning | 実装済み |

## Transforms

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-T01 | shift, scale, slant | TikZ §25.3 Coordinate Transformations | xfm-scope-shift | TZ-P01 | 実装済み |
| TZ-T02 | rotate and transform shape | TikZ §25.3 Coordinate Transformations; TikZ §17.7 Transformations | xfm-rotate-shape | TZ-T01 | 実装済み |
| TZ-T03 | Scoped transform stacks | TikZ §12.3.1 The Scope Environment; §25.3 Coordinate Transformations | xfm-scope-shift | TZ-T01 | 実装済み |
| TZ-T04 | \tikzset / inherited styles on transforms | TikZ §12.4.2 Using Styles to Manage How Pictures Look | xfm-tikzset-inherit | TZ-T03 | 実装済み |

## Matrix, tree, graph

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-M01 | matrix of nodes layout | TikZ §20.1 Overview; Matrix Library §59.1 Matrices of Nodes | matrix-of-nodes | TZ-N01 | 実装済み |
| TZ-M02 | Matrix spacing and cell anchors | TikZ §20.3.2 Setting and Adjusting Column and Row Spacing; §20.4 Anchoring a Matrix | matrix-spacing-anchor | TZ-M01 | 実装済み |
| TZ-M03 | Child / tree growth | TikZ §21.5.2 Default Growth Function | tree-child-growth | TZ-N01, TZ-LIB-trees | 実装済み |
| TZ-M04 | graph syntax nodes and edges | TikZ §19.1 Overview | graph-decl-edges | TZ-N01, TZ-LIB-graphs | 実装済み |
| TZ-M05 | Commutative diagram frontend → matrix AST | tikz-cd manual §1.1 Creating a diagram; §1.2 Inserting arrows | frontend-tikzcd-adapter | TZ-M01 | 実装済み |

## Decorations

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-D01 | Path decorations (snake, zigzag, …) | TikZ §24.1 Overview; Decoration Library §50.3 Path Morphing Decorations | deco-path-snake | TZ-P01, TZ-LIB-decorations | 実装済み |
| TZ-D02 | Brace, markings, text along path | Decoration Library §50.4 Path Replacing Decorations; TikZ §17.8 | deco-brace-text | TZ-D01 | 実装済み |

## Plots and data visualization

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-PL01 | \draw plot and domain sampling | TikZ §22.2 The Plot Path Operation; §22.5 Plotting a Function | plot-domain-sin | TZ-P01 | 実装済み |
| TZ-PL02 | plot file / table input | TikZ §22.4 Plotting Points Read From an External File | plot-table-file | TZ-PL01 | 実装済み |
| TZ-PL03 | datavisualization axes and ticks | Data Visualization §80.1 Overview; §82 Axes | datavis-axes-ticks | TZ-PL01, TZ-LIB-datavis | 実装済み |
| TZ-PL04 | scatter and line datavisualization | Data Visualization §83.3.1 Visualizing Data Points Using Lines; §83.3.2 Visualizing Data Points Using Marks | datavis-charts | TZ-PL03 | 実装済み |

## Graph drawing

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-GD01 | Layered layout (documented specs) | Graph Drawing §31 Graph Drawing Algorithms: Layered Layouts | gd-layered-coords | TZ-M04, TZ-LIB-graphdrawing | 実装済み |
| TZ-GD02 | Force, circular, tree layouts | Graph Drawing §33 Graph Drawing Algorithms: Circular Layouts | gd-layout-suite | TZ-GD01 | 実装済み |

## Foreach

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-F01 | foreach list parsing | Utilities §88 Repeating Things: The Foreach Statement | foreach-simple-list | TZ-P01 | 実装済み |
| TZ-F02 | Ranges and multiple variables | Utilities §88 Repeating Things: The Foreach Statement | foreach-range-multi | TZ-F01 | 実装済み |
| TZ-F03 | Nested foreach loops | Utilities §88 Repeating Things: The Foreach Statement | foreach-nested | TZ-F02 | 実装済み |

## Libraries

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-LIB-angles | angles library drawing semantics | Angle Library §41 | lib-angles | TZ-P06 | 実装済み |
| TZ-LIB-arrows.meta | arrows.meta builtin | Arrow Tip Library §42; TikZ §16.5 | lib-arrows-meta | TZ-A01 | 実装済み |
| TZ-LIB-backgrounds | backgrounds / layers on pictures | Background Library §45 | lib-backgrounds | TZ-P01 | 実装済み |
| TZ-LIB-bbox | local bounding box | Basic Layer §106 Nodes and Shapes (local bounding box) | lib-bbox | TZ-P01 | 実装済み |
| TZ-LIB-calc | calc library | Calc Library §46; TikZ §13.5 | calc-midpoint | TZ-C07 | 実装済み |
| TZ-LIB-decorations | decorations.* builtin | Decoration Library §50.3 Path Morphing Decorations | lib-decorations | TZ-D01 | 実装済み |
| TZ-LIB-fit | fit library | Fitting Library §54 | lib-fit | TZ-N01 | 実装済み |
| TZ-LIB-intersections | intersections library | TikZ §13.3.2 Intersections of Arbitrary Paths | lib-intersections | TZ-C06 | 実装済み |
| TZ-LIB-mindmap | mindmap library | Mindmap Drawing Library §60 | lib-mindmap | TZ-M03 | 実装済み |
| TZ-LIB-patterns | patterns library (built-in names) | Pattern Library §62.1 Form-Only Patterns | lib-patterns | TZ-P14 | 実装済み |
| TZ-LIB-patterns-meta | patterns.meta custom pattern tiles | Pattern Library §62 (patterns.meta) | lib-patterns-meta | TZ-P14, TZ-LIB-patterns | 実装済み |
| TZ-LIB-positioning | positioning library | TikZ §17.5.3 Advanced Placement Options | lib-positioning | TZ-N07 | 実装済み |
| TZ-LIB-quotes | quotes on edges | TikZ §17.12.2 Nodes on Edges: Quotes Syntax; §19 Specifying Graphs | lib-quotes | TZ-M04 | 実装済み |
| TZ-LIB-shadings | shadings library | Shadings Library §69 | lib-shadings | TZ-P12 | 実装済み |
| TZ-LIB-shadows | shadows | Shadows Library §70.3.1 Drop Shadows | lib-shadows | TZ-N01 | 実装済み |
| TZ-LIB-shapes | shapes.* libraries | Shape Library §71.3 Geometric Shapes | lib-shapes | TZ-N05 | 実装済み |
| TZ-LIB-spy | spy library | Spy Library §72.3 The Spy Command | lib-spy | TZ-P01 | 実装済み |
| TZ-LIB-svg.path | svg.path import | TikZ §14.11 The SVG Operation; SVG-Path Library §73 | lib-svg-path | TZ-P01 | 実装済み |
| TZ-LIB-through | through library | Through Library §75 | lib-through | TZ-C01 | 実装済み |
| TZ-LIB-trees | trees library | TikZ §21.5 Placing Child Nodes; Tree Library §76 | lib-trees | TZ-M03 | 実装済み |
| TZ-LIB-graphs | graphs library | TikZ §19.1 Overview | lib-graphs | TZ-M04 | 実装済み |
| TZ-LIB-graphdrawing | graphdrawing library | Graph Drawing §28 Using Graph Drawing in TikZ | lib-graphdrawing | TZ-GD01 | 実装済み |
| TZ-LIB-datavis | datavisualization library | Data Visualization §80.1 Overview | lib-datavis | TZ-PL03 | 実装済み |
| TZ-LIB-fadings | fadings | TikZ §23.4 Fadings; Fading Library §53 | lib-fadings | TZ-P12 | 実装済み |
| TZ-LIB-perspective | perspective (2D projection) | Three Point Perspective Library §63.1 Coordinate Systems | lib-perspective | TZ-C01 | 実装済み |
| TZ-LIB-3d | 3d coords projected to 2D | TikZ §13.2.1 Canvas, XYZ, and Polar Coordinate Systems; Three Dimensional Drawing Library §40 | lib-3d-projection | TZ-C01 | 実装済み |

Full row list and `skip_reason` fields: `tikz-coverage-matrix.json`.
