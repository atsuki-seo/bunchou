# UML coverage matrix

Normative semantics: OMG UML 2.5.1 (`formal/2017-12-05`), Annex A and the Notation subclauses named there.
Machine-readable rows live in `uml-coverage-matrix.json`.

Each live row in `uml-coverage-matrix.json` carries `spec_quote`, `manuscript`, `observation`, and `fail_if`. PlantUML and Mermaid input are outside the test basis. The SUT is `bunchou <manuscript> -o <pdf>`.

| Verdict | Meaning |
| --- | --- |
| 未実装 | Oracle for this obligation is not green yet |
| 進行中 | Partial implementation under test |
| 実装済み | Named oracle green |
| 意図的スキップ | Documented rationale in `skip_reason` |

The primary oracle is CLI PDF drawing semantics and fail-closed exit codes. PlantUML SVG geometry is an optional secondary observation. Graphviz is not used. Image difference is not a primary oracle. UM-X01 through UM-X16 stay skipped.

## annex_a

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-A01 | Class diagram primary symbols are class rectangles | UML 2.5.1 Annex A | kind-class | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A02 | Object diagram primary symbols are instance specifications | UML 2.5.1 Annex A; 9.8.4 | kind-object | ir, layout, pdf-glyphs | UM-A01 | 実装済み |
| UM-A03 | Package diagram primary symbols are packages | UML 2.5.1 Annex A; 12.2.4 | kind-package | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A04 | Component diagram primary symbols are components | UML 2.5.1 Annex A; 11.6.4 | kind-component | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A05 | Composite structure diagram shows internal parts | UML 2.5.1 Annex A; 11.2.4 | kind-composite | ir, layout, pdf-glyphs | UM-A01 | 実装済み |
| UM-A06 | Deployment diagram primary symbols are nodes | UML 2.5.1 Annex A; 19.2.4 | kind-deployment | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A07 | Profile diagram primary symbols are stereotypes | UML 2.5.1 Annex A; 12.3.4 | kind-profile | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A08 | Use case diagram primary symbols are use cases and actors | UML 2.5.1 Annex A; 18.1.4 | kind-usecase | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A09 | Activity diagram primary symbols are actions and control nodes | UML 2.5.1 Annex A; 15.2.4 | kind-activity | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A10 | State machine diagram primary symbols are states | UML 2.5.1 Annex A; 14.2.4 | kind-state | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A11 | Sequence diagram primary symbols are lifelines and messages | UML 2.5.1 Annex A; 17.8.1 | kind-sequence | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A12 | Communication diagram primary symbols are lifelines and links | UML 2.5.1 Annex A; 17.9.1 | kind-communication | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A13 | Interaction overview primary symbols are interaction uses | UML 2.5.1 Annex A; 17.10.1 | kind-interaction | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A14 | Timing diagram primary symbols are timelines | UML 2.5.1 Annex A; 17.11.1 | kind-timing | ir, layout, pdf-glyphs | — | 実装済み |
| UM-A15 | Diagram frame may be omitted; contents still paint | UML 2.5.1 Annex A | annex-frame-optional | ir, layout, pdf-glyphs | UM-A01 | 実装済み |

## classifiers

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-C01 | Class uses a solid rectangle with the class name | UML 2.5.1 §9.2.4, §11.4.4 | class-rectangle-name | ir, layout, pdf-glyphs | UM-A01 | 実装済み |
| UM-C02 | Attributes compartment lists properties | UML 2.5.1 §9.2.4, §9.5.4 | class-attributes | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-C03 | Operations compartment lists operations below attributes | UML 2.5.1 §9.2.4, §11.4.4 | class-operations | ir, layout, pdf-glyphs | UM-C02 | 実装済み |
| UM-C04 | Compartments are separated by a horizontal line | UML 2.5.1 §9.2.4 | class-compartment-separator | ir, layout, pdf-glyphs | UM-C02 | 実装済み |
| UM-C05 | Stereotype is shown in guillemets above the name | UML 2.5.1 §9.2.4, §12.3.4 | class-stereotype | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-C06 | Interface uses classifier notation with «interface» | UML 2.5.1 §10.4.4 | class-interface-keyword | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-C07 | Abstract classifier shows {abstract} or italic name | UML 2.5.1 §9.2.4 | class-abstract | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-C08 | Generalization is a line with a hollow triangle pointing to the general classifier | UML 2.5.1 §9.2.4.2 | class-generalization-hollow | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-C09 | Class metaclass needs no «class» keyword | UML 2.5.1 §11.4.4 | class-no-keyword | ir | UM-C01 | 実装済み |

## relationships

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-R01 | Binary association is a solid line between classifiers | UML 2.5.1 §11.5.4 | assoc-solid-line | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-R02 | Association name is shown near the association | UML 2.5.1 §11.5.4 | assoc-name | ir, layout, pdf-glyphs | UM-R01 | 実装済み |
| UM-R03 | Multiplicity is shown near association ends | UML 2.5.1 §11.5.4 | assoc-multiplicity | ir, layout, pdf-glyphs | UM-R01 | 実装済み |
| UM-R04 | Shared aggregation uses a hollow diamond at the whole end | UML 2.5.1 §11.5.4 | assoc-aggregation-hollow | ir, layout, pdf-glyphs | UM-R01 | 実装済み |
| UM-R05 | Composite aggregation uses a filled diamond at the whole end | UML 2.5.1 §11.5.4 | assoc-composition-filled | ir, layout, pdf-glyphs | UM-R01 | 実装済み |
| UM-R06 | Navigable association end uses an open arrowhead | UML 2.5.1 §11.5.4 | assoc-navigable | ir, layout, pdf-glyphs | UM-R01 | 実装済み |
| UM-R07 | Dependency is a dashed arrow from client to supplier | UML 2.5.1 §7.7.4 | dep-dashed-arrow | ir, layout, pdf-glyphs | UM-C01 | 実装済み |
| UM-R08 | Realization is a dashed line with a hollow triangle | UML 2.5.1 §7.7.4, §10.4.4 | real-dashed-triangle | ir, layout, pdf-glyphs | UM-C06 | 実装済み |

## instances

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-O01 | Instance specification shows underlined name : Classifier | UML 2.5.1 §9.8.4 | object-underlined-name | ir, layout, pdf-glyphs | UM-A02 | 実装済み |
| UM-O02 | Slot is shown as feature = value | UML 2.5.1 §9.8.4 | object-slot | ir, layout, pdf-glyphs | UM-O01 | 実装済み |
| UM-O03 | Link is a solid path between instance specifications | UML 2.5.1 §9.8.4 | object-link | ir, layout, pdf-glyphs | UM-O01 | 実装済み |

## packages

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-P01 | Package is a folder icon with a tab | UML 2.5.1 §12.2.4 | package-folder-tab | ir, layout, pdf-glyphs | UM-A03 | 実装済み |
| UM-P02 | Package members may be shown inside the large rectangle | UML 2.5.1 §12.2.4 | package-members-inside | ir, layout, pdf-glyphs | UM-P01 | 実装済み |
| UM-P03 | Package merge is a dashed line with open arrow and «merge» | UML 2.5.1 §12.2.4 | package-merge | ir, layout, pdf-glyphs | UM-P01 | 実装済み |

## components

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-K01 | Component shows «component» or the component icon | UML 2.5.1 §11.6.4 | component-icon-or-keyword | ir, layout, pdf-glyphs | UM-A04 | 実装済み |
| UM-K02 | Provided interface uses lollipop notation | UML 2.5.1 §10.4.4, §11.6.4 | component-lollipop | ir, layout, pdf-glyphs | UM-K01 | 実装済み |
| UM-K03 | Required interface uses socket notation | UML 2.5.1 §10.4.4, §11.6.4 | component-socket | ir, layout, pdf-glyphs | UM-K01 | 実装済み |
| UM-K04 | Component realization is a dashed hollow triangle | UML 2.5.1 §11.6.4 | component-realization | ir, layout, pdf-glyphs | UM-K01 | 実装済み |

## composite

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-S01 | Part is a nested box inside the classifier | UML 2.5.1 §11.2.4 | composite-part-nested | ir, layout, pdf-glyphs | UM-A05 | 実装済み |
| UM-S02 | Port is a small square on the classifier boundary | UML 2.5.1 §11.2.4 | composite-port-square | ir, layout, pdf-glyphs | UM-A05 | 実装済み |
| UM-S03 | Connector is drawn like an association between parts | UML 2.5.1 §11.2.4 | composite-connector | ir, layout, pdf-glyphs | UM-S01 | 実装済み |

## deployment

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-D01 | Node is a perspective cube labeled with the node name | UML 2.5.1 §19.2.4 | deploy-node-cube | ir, layout, pdf-glyphs | UM-A06 | 実装済み |
| UM-D02 | Artifact uses a class rectangle with «artifact» | UML 2.5.1 §19.3.4 | deploy-artifact | ir, layout, pdf-glyphs | UM-A06 | 実装済み |
| UM-D03 | Deployment outside a node uses a dashed dependency, optionally «deploy» | UML 2.5.1 §19.2.4 | deploy-dashed | ir, layout, pdf-glyphs | UM-D01, UM-D02 | 実装済み |
| UM-D04 | Communication path connects nodes | UML 2.5.1 §19.4 | deploy-communication-path | ir, layout, pdf-glyphs | UM-D01 | 実装済み |

## profile

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-F01 | Stereotype uses class notation with «stereotype» | UML 2.5.1 §12.3.4 | profile-stereotype-keyword | ir, layout, pdf-glyphs | UM-A07 | 実装済み |
| UM-F02 | Profile uses package notation with «profile» | UML 2.5.1 §12.3.4 | profile-package-keyword | ir, layout, pdf-glyphs | UM-A07 | 実装済み |
| UM-F03 | Extension is an arrow with a filled triangle from stereotype to class | UML 2.5.1 §12.3.4 | profile-extension-filled | ir, layout, pdf-glyphs | UM-F01 | 実装済み |

## usecase

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-U01 | Use case is an ellipse containing or labeling the name | UML 2.5.1 §18.1.4 | usecase-ellipse | ir, layout, pdf-glyphs | UM-A08 | 実装済み |
| UM-U02 | Actor is a stick figure with the actor name | UML 2.5.1 §18.1.4 | usecase-actor-stick | ir, layout, pdf-glyphs | UM-A08 | 実装済み |
| UM-U03 | Include is a dashed open arrow labeled «include» | UML 2.5.1 §18.1.4 | usecase-include | ir, layout, pdf-glyphs | UM-U01 | 実装済み |
| UM-U04 | Extend is a dashed open arrow labeled «extend» | UML 2.5.1 §18.1.4 | usecase-extend | ir, layout, pdf-glyphs | UM-U01 | 実装済み |
| UM-U05 | Subject is a rectangle with the name in the top-left and use cases inside | UML 2.5.1 §18.1.4 | usecase-subject | ir, layout, pdf-glyphs | UM-U01 | 実装済み |

## activity

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-Y01 | Action is a rectangle with rounded corners | UML 2.5.1 §15.5.4 | activity-rounded-action | ir, layout, pdf-glyphs | UM-A09 | 実装済み |
| UM-Y02 | Initial node is a solid circle | UML 2.5.1 §15.3.4.1 | activity-initial | ir, layout, pdf-glyphs | UM-A09 | 実装済み |
| UM-Y03 | Activity final node is a bull's eye | UML 2.5.1 §15.3.4.1 | activity-final | ir, layout, pdf-glyphs | UM-A09 | 実装済み |
| UM-Y04 | Decision and merge nodes are diamonds | UML 2.5.1 §15.3.4.3 | activity-decision | ir, layout, pdf-glyphs | UM-A09 | 実装済み |
| UM-Y05 | Fork and join nodes are line segments | UML 2.5.1 §15.3.4.2 | activity-fork-bar | ir, layout, pdf-glyphs | UM-A09 | 実装済み |
| UM-Y06 | Control flow is an open-arrowhead line | UML 2.5.1 §15.2.4 | activity-control-flow | ir, layout, pdf-glyphs | UM-Y01 | 実装済み |
| UM-Y07 | Guard is shown in square brackets near the edge | UML 2.5.1 §15.2.4 | activity-guard | ir, layout, pdf-glyphs | UM-Y06 | 実装済み |

## state

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-T01 | State is a rectangle with rounded corners | UML 2.5.1 §14.2.4.4 | state-rounded | ir, layout, pdf-glyphs | UM-A10 | 実装済み |
| UM-T02 | Initial pseudostate is a filled circle | UML 2.5.1 §14.2.4.6 | state-initial | ir, layout, pdf-glyphs | UM-A10 | 実装済み |
| UM-T03 | Final state is a filled circle inside a hollow circle | UML 2.5.1 §14.2.4.5 | state-final | ir, layout, pdf-glyphs | UM-A10 | 実装済み |
| UM-T04 | Transition is a directed arc that may carry a trigger | UML 2.5.1 §14.2.4.8 | state-transition-trigger | ir, layout, pdf-glyphs | UM-T01 | 実装済み |
| UM-T05 | Composite state shows nested states inside the outer state | UML 2.5.1 §14.2.4.4.1 | state-composite-nested | ir, layout, pdf-glyphs | UM-T01 | 実装済み |

## sequence

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-Q01 | Lifeline is a head rectangle plus a vertical dashed line | UML 2.5.1 §17.3.4 | sequence-lifeline | ir, layout, pdf-glyphs | UM-A11 | 実装済み |
| UM-Q02 | Synchronous call uses a filled arrow head | UML 2.5.1 §17.4.4 | sequence-sync-filled | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |
| UM-Q03 | Asynchronous message uses an open arrow head | UML 2.5.1 §17.4.4 | sequence-async-open | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |
| UM-Q04 | Reply message is a dashed line | UML 2.5.1 §17.4.4 | sequence-reply-dashed | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |
| UM-Q05 | Combined fragment is a solid rectangle with the operator in the upper left | UML 2.5.1 §17.6.4.3 | sequence-fragment-alt | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |
| UM-Q06 | Execution specification is a thin rectangle covering the lifeline | UML 2.5.1 §17.3.4 | sequence-activation | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |
| UM-Q07 | Message line is horizontal from sender to receiver | UML 2.5.1 §17.4.4 | sequence-horizontal-message | ir, layout, pdf-glyphs | UM-Q01 | 実装済み |

## communication

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-M01 | Communication diagram places lifeline heads as nodes | UML 2.5.1 §17.9.1 | comm-lifeline-nodes | ir, layout, pdf-glyphs | UM-A12 | 実装済み |
| UM-M02 | Message carries a sequence expression | UML 2.5.1 §17.9.1.3 | comm-sequence-number | ir, layout, pdf-glyphs | UM-M01 | 実装済み |
| UM-M03 | Small arrow shows communication direction | UML 2.5.1 §17.4.4 | comm-direction-arrow | ir, layout, pdf-glyphs | UM-M01 | 実装済み |

## interaction

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-I01 | Interaction use is a frame labeled ref | UML 2.5.1 §17.7.4, §17.10.1 | io-ref-frame | ir, layout, pdf-glyphs | UM-A13 | 実装済み |
| UM-I02 | Control flow connects interaction uses | UML 2.5.1 §17.10.1 | io-control-flow | ir, layout, pdf-glyphs | UM-I01 | 実装済み |

## timing

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-G01 | State or condition timeline is drawn for a lifeline | UML 2.5.1 §17.11.1 | timing-timeline | ir, layout, pdf-glyphs | UM-A14 | 実装済み |
| UM-G02 | Value change is visible as a level change on the timeline | UML 2.5.1 §17.11.1 | timing-value-change | ir, layout, pdf-glyphs | UM-G01 | 実装済み |
| UM-G03 | Timing diagram shows a linear time axis | UML 2.5.1 §17.11 | timing-axis | ir, layout, pdf-glyphs | UM-G01 | 実装済み |
| UM-G04 | Messages between timing lifelines use message notation | UML 2.5.1 §17.11.1, §17.4.4 | timing-message | ir, layout, pdf-glyphs | UM-G01 | 実装済み |

## negative

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-N01 | Unknown diagram kind is rejected | fail-closed; UML 2.5.1 Annex A | neg-unknown-kind | fail-closed | — | 実装済み |
| UM-N02 | Empty UML body is rejected | fail-closed | neg-empty-body | fail-closed | — | 実装済み |
| UM-N03 | Unclosed brace is rejected | fail-closed | neg-unclosed-brace | fail-closed | — | 実装済み |
| UM-N04 | Broken sequence line is rejected | fail-closed | neg-broken-sequence | fail-closed | — | 実装済み |

## cli

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-L01 | Coverage manuscript with fourteen UML kinds typesets through the CLI | CLI uml: figure | cli-coverage-manuscript | cli-manuscript, pdf-glyphs | UM-A01 | 実装済み |

## skip

| ID | Feature | Manual | Test ID | Oracle | Depends | Status |
| --- | --- | --- | --- | --- | --- | --- |
| UM-X01 | UML Diagram Interchange coordinates | UML 2.5.1 Annex B | skip-di | — | — | 意図的スキップ |
| UM-X02 | Tabular notation for sequence diagrams | UML 2.5.1 Annex D | skip-tabular | — | — | 意図的スキップ |
| UM-X03 | Stereotype image icons | UML 2.5.1 §12.3.4.1 | skip-stereotype-icon | — | — | 意図的スキップ |
| UM-X04 | Inherited members in a lighter color | UML 2.5.1 §9.2.4.2 | skip-inherited-color | — | — | 意図的スキップ |
| UM-X05 | Visibility grouping of features | UML 2.5.1 §9.2.4 | skip-visibility-group | — | — | 意図的スキップ |
| UM-X06 | Named compartments | UML 2.5.1 §9.2.4 | skip-compartment-name | — | — | 意図的スキップ |
| UM-X07 | N-ary association diamond | UML 2.5.1 §11.5.4 | skip-nary-diamond | — | — | 意図的スキップ |
| UM-X08 | Shared-target generalization style | UML 2.5.1 §9.2.4.2 | skip-shared-target | — | — | 意図的スキップ |
| UM-X09 | Use case rectangle with ellipse icon | UML 2.5.1 §18.1.4 | skip-usecase-rect | — | — | 意図的スキップ |
| UM-X10 | Actor as «actor» classifier rectangle | UML 2.5.1 §18.1.4 | skip-actor-rect | — | — | 意図的スキップ |
| UM-X11 | Non-human actor icons | UML 2.5.1 §18.1.4 | skip-actor-icon | — | — | 意図的スキップ |
| UM-X12 | Imported package members dimmed | UML 2.5.1 §12.2.4 | skip-import-dim | — | — | 意図的スキップ |
| UM-X13 | Activity edge connector circles | UML 2.5.1 §15.2.4 | skip-edge-connector | — | — | 意図的スキップ |
| UM-X14 | Ball-and-socket assembly connectors | UML 2.5.1 §11.2.4 | skip-ball-socket-assembly | — | — | 意図的スキップ |
| UM-X15 | ISO notation flag | UML 2.5.1 Annex B | skip-iso | — | — | 意図的スキップ |
| UM-X16 | PlantUML or Mermaid input compatibility | authoring scope | skip-foreign-syntax | — | — | 意図的スキップ |

Full row list and `skip_reason` fields: `uml-coverage-matrix.json`.
