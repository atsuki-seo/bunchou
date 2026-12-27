# TikZ scope in Bunchou

Bunchou treats diagram markup as a figure language, not a full TikZ engine.

## In scope

- Commutative diagrams: `diagram` and `tikzcd` environments (math and figure `diagram:` / `source:`).
- Grid overlays after the diagram matrix: `\draw (row,col) -- (row,col)` and `\node at (row,col) {…}`.
- Figure policy keys `diagramEnvironment` and `wrapBareSource` on the injected stylesheet (`notes.figure`).

## Out of scope

- Arbitrary `\begin{tikzpicture}`.
- Canvas coordinates, calc, positioning libraries, loops, and fills beyond diagram grid rules.
- Parsing or executing full TikZ packages from LaTeX.

New surface syntax should extend the existing diagram grid model, not embed a TeX macro interpreter.