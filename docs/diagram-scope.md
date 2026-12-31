# Diagram scope (UML now, Mermaid later)

You are in the diagram-language scope note. The repository hub is [README.md](../README.md). Sibling indexes: [authoring grammar](authoring-grammar.md), [TikZ scope](tikz-scope.md), [UML coverage matrix](uml-coverage-matrix.md), [example coverage matrix](example-coverage-matrix.md).

Bunchou draws UML inside the library. There is no Graphviz, Java, or LuaTeX step. A later Mermaid frontend is expected to lower to the same **Diagram IR**.

## Pipeline

```
uml: / (later) mermaid:
  → frontend parse
  → DiagramDocument
  → layout family
  → Picture AST
  → Drawing IR
  → figure box on the page
```

`DiagramDocument` is language-neutral. It stores kind, nodes, compartments, edges, sequence messages, fragments, and timing signals. Frontends differ; layout and paint do not.

## Layout families

| Family | UML kinds | Later Mermaid kinds |
| --- | --- | --- |
| compound graph | class, object, package, component, deployment, profile, use case, composite structure, communication | classDiagram |
| control flow | activity, state machine, interaction overview | stateDiagram, flowchart |
| sequence | sequence | sequenceDiagram |
| timing | timing | — |

`DiagramKind.flowchart` is reserved so a Mermaid flowchart can reuse control-flow layout without pretending to be UML.

## Authoring

A `bunchou-figure` fence takes `uml:` and the same caption, width, span, and placement keys as other figures. The first non-empty line of the `uml` body is the diagram kind (`class`, `sequence`, `state`, …).

`mermaid:` is reserved on `FigureBlock`. Until the Mermaid frontend ships, layout rejects it and asks for `uml:`.

PlantUML source compatibility is out of scope. The UML surface is Bunchou’s own line syntax, chosen so class compartments, sequence messages, and state transitions can later share names with Mermaid headers (`classDiagram`, `sequenceDiagram`, `stateDiagram`).

## In scope now

- All fourteen UML 2.5 diagram kinds as notation figures.
- Native layout for the four families above.
- Paint through the existing Picture / Drawing IR path.

Notation coverage against UML 2.5.1 Annex A and the Notation subclauses lives in [uml-coverage-matrix.md](uml-coverage-matrix.md). Run `./tools/run_uml_verify.sh`.

XMI import, round-trip CASE models, and pixel-identical PlantUML output are out of scope.
