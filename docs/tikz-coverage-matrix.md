# TikZ coverage matrix

Normative semantics: [tikz.dev](https://tikz.dev/). Machine-readable rows live in `tikz-coverage-matrix.json`.

Each row tracks one in-scope obligation from `tikz-scope.md`.

| Verdict | Meaning |
| --- | --- |
| 未実装 | No Picture AST → IR → render path yet |
| 進行中 | Partial implementation under test |
| 実装済み | Corpus + tests green |
| 意図的スキップ | Documented rationale in `skip_reason` (JSON) |

Delivery order follows `dependency_order` in the JSON (coordinates & calc → paths → transforms → nodes → tips → matrix/tree/graph → decorations → plot → graph drawing → libraries → foreach).

## Coordinates and calc

| ID | Feature | Manual | Test ID | Depends | Status |
| --- | --- | --- | --- | --- | --- |
| TZ-C01 | Cartesian coordinates (default cm) | TikZ §3.1 | coord-cartesian-line | — | 実装済み |
| TZ-C02 | Polar coordinates | TikZ §3.1 | coord-polar-ray | TZ-C01 | 未実装 |
| TZ-C03 | Canvas coordinates | TikZ §3.1 | coord-canvas-clip | TZ-C01 | 実装済み |
| TZ-C04 | Relative `++` / `+` | TikZ §3.1 | coord-relative-chain | TZ-C01 | 未実装 |
| TZ-C05 | Barycentric | TikZ §3.1 | coord-barycentric | TZ-C01 | 実装済み |
| TZ-C06 | Intersection coords | intersections | coord-intersection | TZ-C01, TZ-P10 | 未実装 |
| TZ-C07 | calc: linear combinations | calc | calc-midpoint | TZ-C01 | 未実装 |
| TZ-C08 | calc: projections | calc | calc-projection | TZ-C07 | 未実装 |
| TZ-C09 | calc: along path | calc | calc-along-path | TZ-C07, TZ-P05 | 未実装 |

## Paths, actions, tips

| ID | Feature | Test ID | Status |
| --- | --- | --- | --- |
| TZ-P01 … TZ-P16 | Path syntax and `\draw`/`\fill`/`\clip`/shade/pattern | `path-*`, `path-arrow-tips-basic` | 未実装 |
| TZ-A01 … TZ-A04 | Arrow tip kinds and arrows.meta | `tips-*` | 未実装 |

## Nodes, transforms, frontends

| ID | Feature | Test ID | Status |
| --- | --- | --- | --- |
| TZ-N01 … TZ-N07 | Nodes, shapes, anchors, positioning | `node-*`, `shapes-*` | 未実装 |
| TZ-T01 … TZ-T04 | Transform stacks and `\tikzset` | `xfm-*` | 未実装 |
| TZ-M01 … TZ-M05 | Matrix, trees, graph, tikzcd adapter | `matrix-*`, `tree-*`, `graph-*`, `frontend-tikzcd-adapter` | 未実装 |

## Decorations, plots, graph drawing, foreach, libraries

| ID | Feature | Test ID | Status |
| --- | --- | --- | --- |
| TZ-D01 … TZ-D02 | Path decorations | `deco-*` | 未実装 |
| TZ-PL01 … TZ-PL04 | Plots and datavisualization | `plot-*`, `datavis-*` | 未実装 |
| TZ-GD01 … TZ-GD02 | Graph drawing layouts | `gd-*` | 未実装 |
| TZ-F01 … TZ-F03 | `\foreach` | `foreach-*` | 未実装 |
| TZ-LIB-* | Builtin library semantics | `lib-*` | 未実装 |

Full row list and `skip_reason` fields: `tikz-coverage-matrix.json`.