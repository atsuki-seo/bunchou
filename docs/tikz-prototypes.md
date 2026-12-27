# TikZ architecture prototypes (throwaway spikes)

Spikes live under `.scratch/tikz-spikes/`. They do not ship; observations here gate the production types in `Sources/BunchouCore/Picture/`.

## Picture AST top-level shape

| Variant | Sketch | Commutative adapter | Lowering |
| --- | --- | --- | --- |
| A: single `PictureElement` enum | `scope`, `path`, `node`, `matrix`, `foreach` cases | `matrix` is one case; tikzcd lowers to it | One `switch`, easy exhaustiveness |
| B: module split (`Scope`, `PathStmt`, …) + wrapper enum | Same cases, spread across files | Adapter returns `[PathStmt]` without touching nodes | More files, harder to see full grammar |

**Observation (inferred from adapter sketch in `.scratch/tikz-spikes/adapter-sketch.swift`):** tikzcd expansion produces alternating `matrix` rows and `\draw` paths. A single enum keeps the expansion composable as `[PictureElement]` without bridging types.

**Choice:** **A** — one `PictureElement` enum with associated values; file split only via `MARK` sections until the module exceeds ~400 LOC.

## `\foreach` parse-time vs lower-time expansion

| | Parse-time expand | Lower-time expand |
| --- | --- | --- |
| TikZ fidelity | Loses loop body for `\tikzset` inside loop | Matches “repeat body under scoped state” |
| Tests | Each iteration is explicit in AST golden | Golden IR stream; smaller AST fixtures |
| Nested loops | AST size explodes on corpus | IR size explodes; AST stays small |

**Observation (`.scratch/tikz-spikes/foreach-count.swift`):** nested `foreach` with a shared `\tikzset` inside the body differs: parse-time duplicates style nodes; lower-time applies one style block per iteration.

**Choice:** **lower-time** expansion; parser stores `ForeachStmt { vars, list, body }` only.

## Drawing IR: flat commands vs light tree

| | Flat `[DrawingCommand]` + push/pop transform | Tree of scoped groups |
| --- | --- | --- |
| PDF paint | Direct emission order | Needs explicit flatten pass |
| Bbox | Single pass accumulate | Two passes or recursive visit |
| Clip stack | Mirror TikZ with clip push/pop ops | Natural nesting |

**Observation:** existing `paintMath` already consumes a flat `[MathDraw]` list.

**Choice:** **flat** `DrawingCommand` stream with `pushTransform` / `popTransform` and `pushClip` / `popClip`.

## Graph drawing: layout-only golden vs paint-together

| | Layout JSON golden | Layout + paint same test |
| --- | --- | --- |
| Regression signal | Node positions only; stable | Picks up stroke/tip drift |
| flake | Low | Font/stroke thresholds |

**Choice:** **layout-first** golden coordinates per `gd-*` case; add paint assertions after tips and fonts are corpus-stable.

## Sprint 1 bundle A+B (throwaway: `.scratch/tikz-spikes/`)

| Decision | Variants | Evidence | Choice |
| --- | --- | --- | --- |
| Lower passes | 1-pass register-as-you-emit vs 2-pass collect then emit | `lower-pass-spike.py`: canonical corpus order OK in 1-pass; forward-ref fit/ix fails 1-pass | **2-pass** `PictureBuildContext` inside `PictureLower.lower` |
| Intersections v1 | Segment flatten (Bezier sample) vs line/arc/circle exact | `intersection-solver-spike.py`: line–line exact; line–circle needs analytic circle primitive; cubic-only corpus not in sprint | **Exact** segment+segment and segment+circle; **flatten** only for non-circle cubics |
| PDF paint | Solid fill only vs Shading/Pattern dictionaries | `pdf-shade-pattern-spike.py`: minimal writer + pdflatex reference both emit `/Type /Shading` and `/Type /Pattern` | **Extend** `PDFWriter` Resources with Shading + tiling Pattern (reject solid-only approximation for sprint gate) |