#!/usr/bin/env python3
"""Write the UML coverage matrix, corpus, and expected oracles from one table."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "uml-coverage-matrix.json"
INDEX = ROOT / "docs" / "uml-coverage-matrix.md"
CORPUS = ROOT / "fixtures" / "uml-corpus"
EXPECTED = CORPUS / "expected.json"

ORACLE_IR = ["ir"]
ORACLE_DRAW = ["ir", "layout", "pdf-glyphs"]
ORACLE_NEG = ["fail-closed"]
ORACLE_CLI = ["cli-manuscript", "pdf-glyphs"]

# One obligation per row. Status starts 未実装; the live oracle decides 実装済み.
ROWS: list[dict] = []


def row(
    id: str,
    group: str,
    feature: str,
    manual: str,
    test_id: str,
    depends: list[str],
    oracle: list[str],
    source: str | None = None,
    expect: dict | None = None,
    skip_reason: str | None = None,
) -> None:
    ROWS.append(
        {
            "id": id,
            "group": group,
            "feature": feature,
            "manual": manual,
            "test_id": test_id,
            "depends": depends,
            "status": "意図的スキップ" if skip_reason else "未実装",
            "skip_reason": skip_reason,
            "oracle": oracle,
            "source": source,
            "expect": expect or {},
        }
    )


# --- Annex A kinds ---
row("UM-A01", "annex_a", "Class diagram primary symbols are class rectangles", "UML 2.5.1 Annex A", "kind-class", [], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder -- Line\n", {"kind": "classDiagram", "glyphs": ["Order", "Line"], "node_shapes": {"Order": "rectangle"}})
row("UM-A02", "annex_a", "Object diagram primary symbols are instance specifications", "UML 2.5.1 Annex A; 9.8.4", "kind-object", ["UM-A01"], ORACLE_DRAW, "object\norder1 : Order\n", {"kind": "objectDiagram", "glyphs": ["order1"], "invariants": ["underline-label"]})
row("UM-A03", "annex_a", "Package diagram primary symbols are packages", "UML 2.5.1 Annex A; 12.2.4", "kind-package", [], ORACLE_DRAW, "package\npackage Sales\n", {"kind": "packageDiagram", "glyphs": ["Sales"], "node_shapes": {"Sales": "package"}})
row("UM-A04", "annex_a", "Component diagram primary symbols are components", "UML 2.5.1 Annex A; 11.6.4", "kind-component", [], ORACLE_DRAW, "component\n[OrderService]\n", {"kind": "componentDiagram", "glyphs": ["OrderService"]})
row("UM-A05", "annex_a", "Composite structure diagram shows internal parts", "UML 2.5.1 Annex A; 11.2.4", "kind-composite", ["UM-A01"], ORACLE_DRAW, "composite\nclass Car {\n  part Wheel\n}\n", {"kind": "compositeStructure", "glyphs": ["Car", "Wheel"]})
row("UM-A06", "annex_a", "Deployment diagram primary symbols are nodes", "UML 2.5.1 Annex A; 19.2.4", "kind-deployment", [], ORACLE_DRAW, "deployment\nnode AppServer\n", {"kind": "deploymentDiagram", "glyphs": ["AppServer"], "node_shapes": {"AppServer": "node3d"}})
row("UM-A07", "annex_a", "Profile diagram primary symbols are stereotypes", "UML 2.5.1 Annex A; 12.3.4", "kind-profile", [], ORACLE_DRAW, "profile\nstereotype Entity\n", {"kind": "profileDiagram", "glyphs": ["Entity"]})
row("UM-A08", "annex_a", "Use case diagram primary symbols are use cases and actors", "UML 2.5.1 Annex A; 18.1.4", "kind-usecase", [], ORACLE_DRAW, "usecase\nactor Customer\nusecase (PlaceOrder)\n", {"kind": "useCaseDiagram", "glyphs": ["Customer", "PlaceOrder"]})
row("UM-A09", "annex_a", "Activity diagram primary symbols are actions and control nodes", "UML 2.5.1 Annex A; 15.2.4", "kind-activity", [], ORACLE_DRAW, "activity\nstart\naction Receive\nstart --> Receive\n", {"kind": "activityDiagram", "glyphs": ["Receive"]})
row("UM-A10", "annex_a", "State machine diagram primary symbols are states", "UML 2.5.1 Annex A; 14.2.4", "kind-state", [], ORACLE_DRAW, "state\nIdle\nRunning\nIdle --> Running\n", {"kind": "stateMachine", "glyphs": ["Idle", "Running"]})
row("UM-A11", "annex_a", "Sequence diagram primary symbols are lifelines and messages", "UML 2.5.1 Annex A; 17.8.1", "kind-sequence", [], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\n", {"kind": "sequenceDiagram", "glyphs": ["Alice", "Bob", "hello"]})
row("UM-A12", "annex_a", "Communication diagram primary symbols are lifelines and links", "UML 2.5.1 Annex A; 17.9.1", "kind-communication", [], ORACLE_DRAW, "communication\nAlice -> Bob : 1: request\n", {"kind": "communicationDiagram", "glyphs": ["Alice", "Bob"]})
row("UM-A13", "annex_a", "Interaction overview primary symbols are interaction uses", "UML 2.5.1 Annex A; 17.10.1", "kind-interaction", [], ORACLE_DRAW, "interaction\nref Login\nref Dashboard\nLogin --> Dashboard\n", {"kind": "interactionOverview", "glyphs": ["Login"]})
row("UM-A14", "annex_a", "Timing diagram primary symbols are timelines", "UML 2.5.1 Annex A; 17.11.1", "kind-timing", [], ORACLE_DRAW, "timing\nsignal Clock\n  0: low\n  10: high\n", {"kind": "timingDiagram", "glyphs": ["Clock"]})
row("UM-A15", "annex_a", "Diagram frame may be omitted; contents still paint", "UML 2.5.1 Annex A", "annex-frame-optional", ["UM-A01"], ORACLE_DRAW, "class\nclass Order\n", {"glyphs": ["Order"], "invariants": ["has-strokes"]})

# --- Classifiers ---
row("UM-C01", "classifiers", "Class uses a solid rectangle with the class name", "UML 2.5.1 §9.2.4, §11.4.4", "class-rectangle-name", ["UM-A01"], ORACLE_DRAW, "class\nclass Order\n", {"glyphs": ["Order"], "node_shapes": {"Order": "rectangle"}, "invariants": ["has-strokes"]})
row("UM-C02", "classifiers", "Attributes compartment lists properties", "UML 2.5.1 §9.2.4, §9.5.4", "class-attributes", ["UM-C01"], ORACLE_DRAW, "class\nclass Order {\n  +id: String\n}\n", {"glyphs": ["+id: String"], "compartments": {"Order": ["+id: String"]}})
row("UM-C03", "classifiers", "Operations compartment lists operations below attributes", "UML 2.5.1 §9.2.4, §11.4.4", "class-operations", ["UM-C02"], ORACLE_DRAW, "class\nclass Order {\n  +id: String\n  +place()\n}\n", {"glyphs": ["+place()"], "compartment_count": {"Order": 2}})
row("UM-C04", "classifiers", "Compartments are separated by a horizontal line", "UML 2.5.1 §9.2.4", "class-compartment-separator", ["UM-C02"], ORACLE_DRAW, "class\nclass Order {\n  +id: String\n  +place()\n}\n", {"invariants": ["compartment-separator"]})
row("UM-C05", "classifiers", "Stereotype is shown in guillemets above the name", "UML 2.5.1 §9.2.4, §12.3.4", "class-stereotype", ["UM-C01"], ORACLE_DRAW, "class\n«entity» class Order\n", {"glyphs": ["«entity»", "Order"], "stereotypes": {"Order": "entity"}})
row("UM-C06", "classifiers", "Interface uses classifier notation with «interface»", "UML 2.5.1 §10.4.4", "class-interface-keyword", ["UM-C01"], ORACLE_DRAW, "class\ninterface Payable\n", {"glyphs": ["Payable"], "stereotypes": {"Payable": "interface"}})
row("UM-C07", "classifiers", "Abstract classifier shows {abstract} or italic name", "UML 2.5.1 §9.2.4", "class-abstract", ["UM-C01"], ORACLE_DRAW, "class\nabstract class Shape\n", {"glyphs": ["Shape", "{abstract}"], "invariants": ["abstract-mark"]})
row("UM-C08", "classifiers", "Generalization is a line with a hollow triangle pointing to the general classifier", "UML 2.5.1 §9.2.4.2", "class-generalization-hollow", ["UM-C01"], ORACLE_DRAW, "class\nclass Order\nclass Document\nOrder --|> Document\n", {"edges": [{"from": "Order", "to": "Document", "relation": "generalization"}], "invariants": ["hollow-triangle-tip"]})
row("UM-C09", "classifiers", "Class metaclass needs no «class» keyword", "UML 2.5.1 §11.4.4", "class-no-keyword", ["UM-C01"], ORACLE_IR, "class\nclass Order\n", {"stereotypes": {"Order": None}})

# --- Relationships ---
row("UM-R01", "relationships", "Binary association is a solid line between classifiers", "UML 2.5.1 §11.5.4", "assoc-solid-line", ["UM-C01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder -- Line\n", {"edges": [{"from": "Order", "to": "Line", "relation": "association"}], "invariants": ["solid-edge"]})
row("UM-R02", "relationships", "Association name is shown near the association", "UML 2.5.1 §11.5.4", "assoc-name", ["UM-R01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder -- Line : contains\n", {"glyphs": ["contains"]})
row("UM-R03", "relationships", "Multiplicity is shown near association ends", "UML 2.5.1 §11.5.4", "assoc-multiplicity", ["UM-R01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder \"1\" -- \"*\" Line\n", {"glyphs": ["1", "*"]})
row("UM-R04", "relationships", "Shared aggregation uses a hollow diamond at the whole end", "UML 2.5.1 §11.5.4", "assoc-aggregation-hollow", ["UM-R01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder o-- Line\n", {"edges": [{"from": "Order", "to": "Line", "relation": "aggregation"}], "invariants": ["hollow-diamond"]})
row("UM-R05", "relationships", "Composite aggregation uses a filled diamond at the whole end", "UML 2.5.1 §11.5.4", "assoc-composition-filled", ["UM-R01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder *-- Line\n", {"edges": [{"from": "Order", "to": "Line", "relation": "composition"}], "invariants": ["filled-diamond"]})
row("UM-R06", "relationships", "Navigable association end uses an open arrowhead", "UML 2.5.1 §11.5.4", "assoc-navigable", ["UM-R01"], ORACLE_DRAW, "class\nclass Order\nclass Line\nOrder --> Line\n", {"edges": [{"from": "Order", "to": "Line", "relation": "directed"}], "invariants": ["open-arrow-tip"]})
row("UM-R07", "relationships", "Dependency is a dashed arrow from client to supplier", "UML 2.5.1 §7.7.4", "dep-dashed-arrow", ["UM-C01"], ORACLE_DRAW, "class\nclass Order\nclass Payment\nOrder ..> Payment\n", {"edges": [{"from": "Order", "to": "Payment", "relation": "dependency", "dashed": True}], "invariants": ["dashed-edge", "open-arrow-tip"]})
row("UM-R08", "relationships", "Realization is a dashed line with a hollow triangle", "UML 2.5.1 §7.7.4, §10.4.4", "real-dashed-triangle", ["UM-C06"], ORACLE_DRAW, "class\nclass Order\ninterface Payable\nOrder ..|> Payable\n", {"edges": [{"from": "Order", "to": "Payable", "relation": "realization", "dashed": True}], "invariants": ["hollow-triangle-tip", "dashed-edge"]})

# --- Instances ---
row("UM-O01", "instances", "Instance specification shows underlined name : Classifier", "UML 2.5.1 §9.8.4", "object-underlined-name", ["UM-A02"], ORACLE_DRAW, "object\norder1 : Order\n", {"glyphs": ["order1 : Order"], "invariants": ["underline-label"]})
row("UM-O02", "instances", "Slot is shown as feature = value", "UML 2.5.1 §9.8.4", "object-slot", ["UM-O01"], ORACLE_DRAW, "object\norder1 : Order {\n  id = 7\n}\n", {"glyphs": ["id = 7"]})
row("UM-O03", "instances", "Link is a solid path between instance specifications", "UML 2.5.1 §9.8.4", "object-link", ["UM-O01"], ORACLE_DRAW, "object\norder1 : Order\nline1 : Line\norder1 -- line1\n", {"edges": [{"from": "order1", "to": "line1", "relation": "association"}], "invariants": ["solid-edge"]})

# --- Packages ---
row("UM-P01", "packages", "Package is a folder icon with a tab", "UML 2.5.1 §12.2.4", "package-folder-tab", ["UM-A03"], ORACLE_DRAW, "package\npackage Sales\n", {"invariants": ["package-tab"]})
row("UM-P02", "packages", "Package members may be shown inside the large rectangle", "UML 2.5.1 §12.2.4", "package-members-inside", ["UM-P01"], ORACLE_DRAW, "package\npackage Sales {\n  class Order\n}\n", {"glyphs": ["Sales", "Order"], "parents": {"Order": "Sales"}, "invariants": ["child-inside-parent"]})
row("UM-P03", "packages", "Package merge is a dashed line with open arrow and «merge»", "UML 2.5.1 §12.2.4", "package-merge", ["UM-P01"], ORACLE_DRAW, "package\npackage Sales\npackage Inventory\nSales ..> Inventory : «merge»\n", {"glyphs": ["«merge»"], "invariants": ["dashed-edge", "open-arrow-tip"]})

# --- Components ---
row("UM-K01", "components", "Component shows «component» or the component icon", "UML 2.5.1 §11.6.4", "component-icon-or-keyword", ["UM-A04"], ORACLE_DRAW, "component\n[OrderService]\n", {"invariants": ["component-icon"]})
row("UM-K02", "components", "Provided interface uses lollipop notation", "UML 2.5.1 §10.4.4, §11.6.4", "component-lollipop", ["UM-K01"], ORACLE_DRAW, "component\n[OrderService]\nprovided OrderService IOrder\n", {"glyphs": ["IOrder"], "node_shapes": {"IOrder": "provided"}, "invariants": ["lollipop"]})
row("UM-K03", "components", "Required interface uses socket notation", "UML 2.5.1 §10.4.4, §11.6.4", "component-socket", ["UM-K01"], ORACLE_DRAW, "component\n[OrderService]\nrequired OrderService IPay\n", {"glyphs": ["IPay"], "node_shapes": {"IPay": "required"}, "invariants": ["socket"]})
row("UM-K04", "components", "Component realization is a dashed hollow triangle", "UML 2.5.1 §11.6.4", "component-realization", ["UM-K01"], ORACLE_DRAW, "component\n[OrderService]\nclass OrderServiceImpl\nOrderServiceImpl ..|> OrderService\n", {"edges": [{"relation": "realization"}], "invariants": ["hollow-triangle-tip"]})

# --- Composite structure ---
row("UM-S01", "composite", "Part is a nested box inside the classifier", "UML 2.5.1 §11.2.4", "composite-part-nested", ["UM-A05"], ORACLE_DRAW, "composite\nclass Car {\n  part Wheel\n}\n", {"parents": {"Wheel": "Car"}, "invariants": ["child-inside-parent"]})
row("UM-S02", "composite", "Port is a small square on the classifier boundary", "UML 2.5.1 §11.2.4", "composite-port-square", ["UM-A05"], ORACLE_DRAW, "composite\nclass Car {\n  port Axle\n}\n", {"node_shapes": {"Axle": "port"}, "invariants": ["port-on-boundary"]})
row("UM-S03", "composite", "Connector is drawn like an association between parts", "UML 2.5.1 §11.2.4", "composite-connector", ["UM-S01"], ORACLE_DRAW, "composite\nclass Car {\n  part Left\n  part Right\n  Left -- Right\n}\n", {"edges": [{"from": "Left", "to": "Right"}], "invariants": ["solid-edge"]})

# --- Deployment ---
row("UM-D01", "deployment", "Node is a perspective cube labeled with the node name", "UML 2.5.1 §19.2.4", "deploy-node-cube", ["UM-A06"], ORACLE_DRAW, "deployment\nnode AppServer\n", {"invariants": ["cube-node"]})
row("UM-D02", "deployment", "Artifact uses a class rectangle with «artifact»", "UML 2.5.1 §19.3.4", "deploy-artifact", ["UM-A06"], ORACLE_DRAW, "deployment\nartifact app.war\n", {"glyphs": ["app.war"], "stereotypes": {"app.war": "artifact"}})
row("UM-D03", "deployment", "Deployment outside a node uses a dashed dependency, optionally «deploy»", "UML 2.5.1 §19.2.4", "deploy-dashed", ["UM-D01", "UM-D02"], ORACLE_DRAW, "deployment\nartifact app.war\nnode AppServer\napp.war ..> AppServer : «deploy»\n", {"glyphs": ["«deploy»"], "invariants": ["dashed-edge"]})
row("UM-D04", "deployment", "Communication path connects nodes", "UML 2.5.1 §19.4", "deploy-communication-path", ["UM-D01"], ORACLE_DRAW, "deployment\nnode AppServer\nnode Database\nAppServer -- Database\n", {"edges": [{"from": "AppServer", "to": "Database"}], "invariants": ["solid-edge"]})

# --- Profile ---
row("UM-F01", "profile", "Stereotype uses class notation with «stereotype»", "UML 2.5.1 §12.3.4", "profile-stereotype-keyword", ["UM-A07"], ORACLE_DRAW, "profile\nstereotype Entity\n", {"glyphs": ["Entity"], "stereotypes": {"Entity": "stereotype"}})
row("UM-F02", "profile", "Profile uses package notation with «profile»", "UML 2.5.1 §12.3.4", "profile-package-keyword", ["UM-A07"], ORACLE_DRAW, "profile\nprofile SalesProfile\n", {"glyphs": ["SalesProfile", "«profile»"], "invariants": ["package-tab"]})
row("UM-F03", "profile", "Extension is an arrow with a filled triangle from stereotype to class", "UML 2.5.1 §12.3.4", "profile-extension-filled", ["UM-F01"], ORACLE_DRAW, "profile\nstereotype Entity\nclass Order\nEntity --|> Order : extension\n", {"invariants": ["filled-triangle-tip"]})

# --- Use cases ---
row("UM-U01", "usecase", "Use case is an ellipse containing or labeling the name", "UML 2.5.1 §18.1.4", "usecase-ellipse", ["UM-A08"], ORACLE_DRAW, "usecase\nusecase (PlaceOrder)\n", {"node_shapes": {"PlaceOrder": "ellipse"}, "glyphs": ["PlaceOrder"]})
row("UM-U02", "usecase", "Actor is a stick figure with the actor name", "UML 2.5.1 §18.1.4", "usecase-actor-stick", ["UM-A08"], ORACLE_DRAW, "usecase\nactor Customer\n", {"node_shapes": {"Customer": "actor"}, "glyphs": ["Customer"], "invariants": ["actor-stick"]})
row("UM-U03", "usecase", "Include is a dashed open arrow labeled «include»", "UML 2.5.1 §18.1.4", "usecase-include", ["UM-U01"], ORACLE_DRAW, "usecase\nusecase (PlaceOrder)\nusecase (Pay)\nPlaceOrder ..> Pay : «include»\n", {"glyphs": ["«include»"], "edges": [{"relation": "include"}], "invariants": ["dashed-edge", "open-arrow-tip"]})
row("UM-U04", "usecase", "Extend is a dashed open arrow labeled «extend»", "UML 2.5.1 §18.1.4", "usecase-extend", ["UM-U01"], ORACLE_DRAW, "usecase\nusecase (PlaceOrder)\nusecase (Help)\nHelp ..> PlaceOrder : «extend»\n", {"glyphs": ["«extend»"], "edges": [{"relation": "extend"}], "invariants": ["dashed-edge", "open-arrow-tip"]})
row("UM-U05", "usecase", "Subject is a rectangle with the name in the top-left and use cases inside", "UML 2.5.1 §18.1.4", "usecase-subject", ["UM-U01"], ORACLE_DRAW, "usecase\nsubject Sales {\n  usecase (PlaceOrder)\n}\n", {"glyphs": ["Sales", "PlaceOrder"], "invariants": ["child-inside-parent"]})

# --- Activity ---
row("UM-Y01", "activity", "Action is a rectangle with rounded corners", "UML 2.5.1 §15.5.4", "activity-rounded-action", ["UM-A09"], ORACLE_DRAW, "activity\naction Receive\n", {"node_shapes": {"Receive": "rounded"}, "invariants": ["rounded-rect"]})
row("UM-Y02", "activity", "Initial node is a solid circle", "UML 2.5.1 §15.3.4.1", "activity-initial", ["UM-A09"], ORACLE_DRAW, "activity\nstart\naction Receive\nstart --> Receive\n", {"invariants": ["filled-circle"]})
row("UM-Y03", "activity", "Activity final node is a bull's eye", "UML 2.5.1 §15.3.4.1", "activity-final", ["UM-A09"], ORACLE_DRAW, "activity\naction Receive\nReceive --> end\n", {"invariants": ["bullseye"]})
row("UM-Y04", "activity", "Decision and merge nodes are diamonds", "UML 2.5.1 §15.3.4.3", "activity-decision", ["UM-A09"], ORACLE_DRAW, "activity\ndecision Valid?\n", {"node_shapes": {"Valid?": "diamond"}})
row("UM-Y05", "activity", "Fork and join nodes are line segments", "UML 2.5.1 §15.3.4.2", "activity-fork-bar", ["UM-A09"], ORACLE_DRAW, "activity\nfork\n", {"node_shapes": {"fork": "bar"}})
row("UM-Y06", "activity", "Control flow is an open-arrowhead line", "UML 2.5.1 §15.2.4", "activity-control-flow", ["UM-Y01"], ORACLE_DRAW, "activity\naction Receive\naction Ship\nReceive --> Ship\n", {"invariants": ["open-arrow-tip"]})
row("UM-Y07", "activity", "Guard is shown in square brackets near the edge", "UML 2.5.1 §15.2.4", "activity-guard", ["UM-Y06"], ORACLE_DRAW, "activity\naction Receive\naction Ship\nReceive --> Ship : [ok]\n", {"glyphs": ["[ok]"]})

# --- State ---
row("UM-T01", "state", "State is a rectangle with rounded corners", "UML 2.5.1 §14.2.4.4", "state-rounded", ["UM-A10"], ORACLE_DRAW, "state\nIdle\n", {"node_shapes": {"Idle": "rounded"}, "invariants": ["rounded-rect"]})
row("UM-T02", "state", "Initial pseudostate is a filled circle", "UML 2.5.1 §14.2.4.6", "state-initial", ["UM-A10"], ORACLE_DRAW, "state\n[*] --> Idle\n", {"invariants": ["filled-circle"]})
row("UM-T03", "state", "Final state is a filled circle inside a hollow circle", "UML 2.5.1 §14.2.4.5", "state-final", ["UM-A10"], ORACLE_DRAW, "state\nIdle --> [*]\n", {"invariants": ["bullseye"]})
row("UM-T04", "state", "Transition is a directed arc that may carry a trigger", "UML 2.5.1 §14.2.4.8", "state-transition-trigger", ["UM-T01"], ORACLE_DRAW, "state\nIdle --> Running : start\n", {"glyphs": ["start"], "edges": [{"from": "Idle", "to": "Running"}], "invariants": ["open-arrow-tip"]})
row("UM-T05", "state", "Composite state shows nested states inside the outer state", "UML 2.5.1 §14.2.4.4.1", "state-composite-nested", ["UM-T01"], ORACLE_DRAW, "state\nstate Active {\n  Idle\n  Running\n}\n", {"parents": {"Idle": "Active"}, "invariants": ["child-inside-parent"]})

# --- Sequence ---
row("UM-Q01", "sequence", "Lifeline is a head rectangle plus a vertical dashed line", "UML 2.5.1 §17.3.4", "sequence-lifeline", ["UM-A11"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\n", {"invariants": ["lifeline-dashed"]})
row("UM-Q02", "sequence", "Synchronous call uses a filled arrow head", "UML 2.5.1 §17.4.4", "sequence-sync-filled", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\n", {"invariants": ["filled-arrow-tip"]})
row("UM-Q03", "sequence", "Asynchronous message uses an open arrow head", "UML 2.5.1 §17.4.4", "sequence-async-open", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice ->> Bob : ping\n", {"invariants": ["open-arrow-tip"]})
row("UM-Q04", "sequence", "Reply message is a dashed line", "UML 2.5.1 §17.4.4", "sequence-reply-dashed", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nBob --> Alice : hi\n", {"invariants": ["dashed-edge"]})
row("UM-Q05", "sequence", "Combined fragment is a solid rectangle with the operator in the upper left", "UML 2.5.1 §17.6.4.3", "sequence-fragment-alt", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\nalt success\n  Alice -> Bob : ok\nend\n", {"glyphs": ["alt"], "invariants": ["fragment-frame"]})
row("UM-Q06", "sequence", "Execution specification is a thin rectangle covering the lifeline", "UML 2.5.1 §17.3.4", "sequence-activation", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nactivate Bob\nAlice -> Bob : hello\ndeactivate Bob\n", {"invariants": ["activation-bar"]})
row("UM-Q07", "sequence", "Message line is horizontal from sender to receiver", "UML 2.5.1 §17.4.4", "sequence-horizontal-message", ["UM-Q01"], ORACLE_DRAW, "sequence\nparticipant Alice\nparticipant Bob\nAlice -> Bob : hello\n", {"invariants": ["horizontal-message"]})

# --- Communication ---
row("UM-M01", "communication", "Communication diagram places lifeline heads as nodes", "UML 2.5.1 §17.9.1", "comm-lifeline-nodes", ["UM-A12"], ORACLE_DRAW, "communication\nAlice -> Bob : 1: request\n", {"glyphs": ["Alice", "Bob"]})
row("UM-M02", "communication", "Message carries a sequence expression", "UML 2.5.1 §17.9.1.3", "comm-sequence-number", ["UM-M01"], ORACLE_DRAW, "communication\nAlice -> Bob : 1: request\n", {"glyphs": ["1"]})
row("UM-M03", "communication", "Small arrow shows communication direction", "UML 2.5.1 §17.4.4", "comm-direction-arrow", ["UM-M01"], ORACLE_DRAW, "communication\nAlice -> Bob : 1: request\n", {"edges": [{"from": "Alice", "to": "Bob", "relation": "message"}], "invariants": ["open-arrow-tip"]})

# --- Interaction overview ---
row("UM-I01", "interaction", "Interaction use is a frame labeled ref", "UML 2.5.1 §17.7.4, §17.10.1", "io-ref-frame", ["UM-A13"], ORACLE_DRAW, "interaction\nref Login\n", {"glyphs": ["ref", "Login"], "invariants": ["has-strokes"]})
row("UM-I02", "interaction", "Control flow connects interaction uses", "UML 2.5.1 §17.10.1", "io-control-flow", ["UM-I01"], ORACLE_DRAW, "interaction\nref Login\nref Dashboard\nLogin --> Dashboard\n", {"edges": [{"from": "Login", "to": "Dashboard"}], "invariants": ["open-arrow-tip"]})

# --- Timing ---
row("UM-G01", "timing", "State or condition timeline is drawn for a lifeline", "UML 2.5.1 §17.11.1", "timing-timeline", ["UM-A14"], ORACLE_DRAW, "timing\nsignal Clock\n  0: low\n  10: high\n", {"invariants": ["waveform"]})
row("UM-G02", "timing", "Value change is visible as a level change on the timeline", "UML 2.5.1 §17.11.1", "timing-value-change", ["UM-G01"], ORACLE_DRAW, "timing\nsignal Clock\n  0: low\n  10: high\n  20: low\n", {"invariants": ["waveform-level-change"]})
row("UM-G03", "timing", "Timing diagram shows a linear time axis", "UML 2.5.1 §17.11", "timing-axis", ["UM-G01"], ORACLE_DRAW, "timing\nsignal Clock\n  0: low\n  10: high\n", {"glyphs": ["t"], "invariants": ["time-axis"]})
row("UM-G04", "timing", "Messages between timing lifelines use message notation", "UML 2.5.1 §17.11.1, §17.4.4", "timing-message", ["UM-G01"], ORACLE_DRAW, "timing\nsignal Clock\n  0: low\nsignal Reset\n  0: low\nClock -> Reset : tick\n", {"glyphs": ["tick"]})

# --- Negative ---
row("UM-N01", "negative", "Unknown diagram kind is rejected", "fail-closed; UML 2.5.1 Annex A", "neg-unknown-kind", [], ORACLE_NEG, "gantt\nTask A\n", {"throws": True})
row("UM-N02", "negative", "Empty UML body is rejected", "fail-closed", "neg-empty-body", [], ORACLE_NEG, "class\n", {"throws": True})
row("UM-N03", "negative", "Unclosed brace is rejected", "fail-closed", "neg-unclosed-brace", [], ORACLE_NEG, "class\nclass Order {\n  +id: String\n", {"throws": True})
row("UM-N04", "negative", "Broken sequence line is rejected", "fail-closed", "neg-broken-sequence", [], ORACLE_NEG, "sequence\nthis is not a message\n", {"throws": True})

# --- CLI ---
row("UM-L01", "cli", "Coverage manuscript with fourteen UML kinds typesets through the CLI", "CLI uml: figure", "cli-coverage-manuscript", ["UM-A01"], ORACLE_CLI, None, {"manuscript": "examples/coverage-uml.bch", "needles": ["COV_UML_BODY", "クラス図の注文と明細", "シーケンス図の挨拶", "+id: String", "order1 : Order"]})

# --- Intentional skips ---
row("UM-X01", "skip", "UML Diagram Interchange coordinates", "UML 2.5.1 Annex B", "skip-di", [], [], skip_reason="Annex B interchanges modeler-chosen positions. Notation geometry stays in the UML clauses.")
row("UM-X02", "skip", "Tabular notation for sequence diagrams", "UML 2.5.1 Annex D", "skip-tabular", [], [], skip_reason="Annex D is an optional alternative to sequence diagram notation.")
row("UM-X03", "skip", "Stereotype image icons", "UML 2.5.1 §12.3.4.1", "skip-stereotype-icon", [], [], skip_reason="Icon presentation needs attached Image values. Guillemet text is the required notation.")
row("UM-X04", "skip", "Inherited members in a lighter color", "UML 2.5.1 §9.2.4.2", "skip-inherited-color", [], [], skip_reason="The clause says a conforming implementation does not need to provide this option.")
row("UM-X05", "skip", "Visibility grouping of features", "UML 2.5.1 §9.2.4", "skip-visibility-group", [], [], skip_reason="Visibility grouping is optional. A conforming tool need not support it.")
row("UM-X06", "skip", "Named compartments", "UML 2.5.1 §9.2.4", "skip-compartment-name", [], [], skip_reason="Compartment naming is optional.")
row("UM-X07", "skip", "N-ary association diamond", "UML 2.5.1 §11.5.4", "skip-nary-diamond", [], [], skip_reason="Binary associations use the solid-line form. The diamond form is required only for more than two ends.")
row("UM-X08", "skip", "Shared-target generalization style", "UML 2.5.1 §9.2.4.2", "skip-shared-target", [], [], skip_reason="Shared-target style is an alternative to separate-target style.")
row("UM-X09", "skip", "Use case rectangle with ellipse icon", "UML 2.5.1 §18.1.4", "skip-usecase-rect", [], [], skip_reason="Ellipse notation is the primary use-case symbol. The rectangle form is an alternative.")
row("UM-X10", "skip", "Actor as «actor» classifier rectangle", "UML 2.5.1 §18.1.4", "skip-actor-rect", [], [], skip_reason="Stick-figure notation is the primary actor symbol. The rectangle form is an alternative.")
row("UM-X11", "skip", "Non-human actor icons", "UML 2.5.1 §18.1.4", "skip-actor-icon", [], [], skip_reason="Other actor icons may be used. The stick man is the specified default.")
row("UM-X12", "skip", "Imported package members dimmed", "UML 2.5.1 §12.2.4", "skip-import-dim", [], [], skip_reason="Distinct color or dimming of imported members is optional.")
row("UM-X13", "skip", "Activity edge connector circles", "UML 2.5.1 §15.2.4", "skip-edge-connector", [], [], skip_reason="Connector circles are purely notational and do not change the model.")
row("UM-X14", "skip", "Ball-and-socket assembly connectors", "UML 2.5.1 §11.2.4", "skip-ball-socket-assembly", [], [], skip_reason="The clause says a conforming tool does not need to implement ball-and-socket assembly.")
row("UM-X15", "skip", "ISO notation flag", "UML 2.5.1 Annex B", "skip-iso", [], [], skip_reason="isIso is a diagram-interchange flag, not a second drawing language.")
row("UM-X16", "skip", "PlantUML or Mermaid input compatibility", "authoring scope", "skip-foreign-syntax", [], [], skip_reason="The test basis is UML 2.5.1 notation. Foreign input syntax is outside that basis.")


def matrix_item(r: dict) -> dict:
    return {
        "id": r["id"],
        "group": r["group"],
        "feature": r["feature"],
        "manual": r["manual"],
        "test_id": r["test_id"],
        "depends": r["depends"],
        "status": r["status"],
        "skip_reason": r["skip_reason"],
        "oracle": r["oracle"],
    }


def write_index(items: list[dict]) -> None:
    groups: dict[str, list[dict]] = {}
    for item in items:
        groups.setdefault(item["group"], []).append(item)
    lines = [
        "# UML coverage matrix",
        "",
        "Normative semantics: OMG UML 2.5.1 (`formal/2017-12-05`), Annex A and the Notation subclauses named there.",
        "Machine-readable rows live in `uml-coverage-matrix.json`.",
        "",
        "Each live row in `uml-coverage-matrix.json` carries `spec_quote`, `manuscript`, `observation`, and `fail_if`. PlantUML and Mermaid input are outside the test basis. The SUT is `bunchou <manuscript> -o <pdf>`.",
        "",
        "| Verdict | Meaning |",
        "| --- | --- |",
        "| 未実装 | Oracle for this obligation is not green yet |",
        "| 進行中 | Partial implementation under test |",
        "| 実装済み | Named oracle green |",
        "| 意図的スキップ | Documented rationale in `skip_reason` |",
        "",
        "The primary oracle is CLI PDF drawing semantics and fail-closed exit codes. PlantUML SVG geometry is an optional secondary observation. Graphviz is not used. Image difference is not a primary oracle. UM-X01 through UM-X16 stay skipped.",
        "",
    ]
    for group, rows in groups.items():
        lines.append(f"## {group}")
        lines.append("")
        lines.append("| ID | Feature | Manual | Test ID | Oracle | Depends | Status |")
        lines.append("| --- | --- | --- | --- | --- | --- | --- |")
        for item in rows:
            dep = ", ".join(item["depends"]) if item["depends"] else "—"
            oracle = ", ".join(item["oracle"]) if item["oracle"] else "—"
            lines.append(
                f"| {item['id']} | {item['feature']} | {item['manual']} | {item['test_id']} | {oracle} | {dep} | {item['status']} |"
            )
        lines.append("")
    lines.append("Full row list and `skip_reason` fields: `uml-coverage-matrix.json`.")
    lines.append("")
    INDEX.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    CORPUS.mkdir(parents=True, exist_ok=True)
    previous: dict[str, dict] = {}
    if MATRIX.is_file():
        previous = {item["id"]: item for item in json.loads(MATRIX.read_text(encoding="utf-8")).get("items", [])}
    items = []
    for r in ROWS:
        item = matrix_item(r)
        old = previous.get(r["id"])
        if old:
            if not r["skip_reason"]:
                item["status"] = old.get("status", item["status"])
                item["skip_reason"] = old.get("skip_reason")
            for key in (
                "spec_quote",
                "spec_clause",
                "observation",
                "fail_if",
                "manuscript",
                "primary_oracle",
                "secondary_oracle",
            ):
                if key in old:
                    item[key] = old[key]
        items.append(item)
    payload = {
        "version": 1,
        "normative": "OMG UML 2.5.1 formal/2017-12-05 Annex A and Notation subclauses",
        "reference_impl": (
            "none; UML 2.5.1 is normative. PlantUML SVG is an optional "
            "secondary observation. Graphviz is not used."
        ),
        "status_values": ["未実装", "実装済み", "意図的スキップ", "進行中"],
        "dependency_order": [
            "annex_a",
            "classifiers",
            "relationships",
            "instances",
            "packages",
            "components",
            "composite",
            "deployment",
            "profile",
            "usecase",
            "activity",
            "state",
            "sequence",
            "communication",
            "interaction",
            "timing",
            "negative",
            "cli",
            "skip",
        ],
        "items": items,
    }
    MATRIX.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_index(items)
    expected: dict[str, dict] = {}
    for r in ROWS:
        if r["skip_reason"]:
            continue
        if r["source"] is not None:
            (CORPUS / f"{r['test_id']}.uml").write_text(r["source"], encoding="utf-8")
        expected[r["test_id"]] = {
            "id": r["id"],
            "oracle": r["oracle"],
            **r["expect"],
        }
    EXPECTED.write_text(json.dumps(expected, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(items)} rows, {len(expected)} live oracles")


if __name__ == "__main__":
    main()
