import Foundation

/// Language-neutral diagram document. UML and a later Mermaid frontend both lower here.
public enum DiagramFrontend: String, Sendable, Equatable {
    case uml
    case mermaid
}

public enum DiagramLayoutFamily: String, Sendable, Equatable {
    case compoundGraph
    case controlFlow
    case sequence
    case timing
}

public enum DiagramKind: String, Sendable, Equatable, CaseIterable {
    case classDiagram
    case objectDiagram
    case packageDiagram
    case componentDiagram
    case deploymentDiagram
    case profileDiagram
    case useCaseDiagram
    case compositeStructure
    case communicationDiagram
    case activityDiagram
    case stateMachine
    case interactionOverview
    case sequenceDiagram
    case timingDiagram
    /// Reserved for a Mermaid flowchart frontend. UML does not emit this kind.
    case flowchart

    public var layoutFamily: DiagramLayoutFamily {
        switch self {
        case .classDiagram, .objectDiagram, .packageDiagram, .componentDiagram,
             .deploymentDiagram, .profileDiagram, .useCaseDiagram, .compositeStructure,
             .communicationDiagram:
            return .compoundGraph
        case .activityDiagram, .stateMachine, .interactionOverview, .flowchart:
            return .controlFlow
        case .sequenceDiagram:
            return .sequence
        case .timingDiagram:
            return .timing
        }
    }

    public static func parseHeader(_ raw: String) -> DiagramKind? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .lowercased()
        switch t {
        case "class", "classdiagram": return .classDiagram
        case "object", "objectdiagram": return .objectDiagram
        case "package", "packagediagram": return .packageDiagram
        case "component", "componentdiagram": return .componentDiagram
        case "deployment", "deploymentdiagram": return .deploymentDiagram
        case "profile", "profilediagram": return .profileDiagram
        case "usecase", "usecasediagram": return .useCaseDiagram
        case "composite", "compositestructure", "compositestructurediagram": return .compositeStructure
        case "communication", "communicationdiagram": return .communicationDiagram
        case "activity", "activitydiagram": return .activityDiagram
        case "state", "statemachine", "statediagram": return .stateMachine
        case "interaction", "interactionoverview", "interactionoverviewdiagram": return .interactionOverview
        case "sequence", "sequencediagram": return .sequenceDiagram
        case "timing", "timingdiagram": return .timingDiagram
        case "flowchart", "graph": return .flowchart
        default: return nil
        }
    }
}

public enum DiagramNodeShape: String, Sendable, Equatable {
    case rectangle
    case ellipse
    case diamond
    case circle
    case actor
    case package
    case component
    case node3d
    case bar
    case note
    case initial
    case finalState
    case frame
    case rounded
    case port
    case provided
    case required
}

public struct DiagramCompartment: Sendable, Equatable {
    public var lines: [String]

    public init(lines: [String] = []) {
        self.lines = lines
    }
}

public struct DiagramNode: Sendable, Equatable {
    public var id: String
    public var label: String
    public var stereotype: String?
    public var shape: DiagramNodeShape
    public var compartments: [DiagramCompartment]
    public var parentId: String?
    public var underline: Bool
    public var isAbstract: Bool

    public init(
        id: String,
        label: String,
        stereotype: String? = nil,
        shape: DiagramNodeShape = .rectangle,
        compartments: [DiagramCompartment] = [],
        parentId: String? = nil,
        underline: Bool = false,
        isAbstract: Bool = false
    ) {
        self.id = id
        self.label = label
        self.stereotype = stereotype
        self.shape = shape
        self.compartments = compartments
        self.parentId = parentId
        self.underline = underline
        self.isAbstract = isAbstract
    }
}

public enum DiagramRelation: String, Sendable, Equatable {
    case association
    case directed
    case dependency
    case generalization
    case realization
    case composition
    case aggregation
    case message
    case returnMessage
    case transition
    case include
    case extend
}

public struct DiagramEdge: Sendable, Equatable {
    public var from: String
    public var to: String
    public var relation: DiagramRelation
    public var label: String?
    public var fromMultiplicity: String?
    public var toMultiplicity: String?
    public var dashed: Bool
    public var async: Bool

    public init(
        from: String,
        to: String,
        relation: DiagramRelation,
        label: String? = nil,
        fromMultiplicity: String? = nil,
        toMultiplicity: String? = nil,
        dashed: Bool = false,
        async: Bool = false
    ) {
        self.from = from
        self.to = to
        self.relation = relation
        self.label = label
        self.fromMultiplicity = fromMultiplicity
        self.toMultiplicity = toMultiplicity
        self.dashed = dashed
        self.async = async
    }
}

public struct DiagramMessage: Sendable, Equatable {
    public var from: String
    public var to: String
    public var text: String
    public var dashed: Bool
    public var async: Bool

    public init(from: String, to: String, text: String, dashed: Bool = false, async: Bool = false) {
        self.from = from
        self.to = to
        self.text = text
        self.dashed = dashed
        self.async = async
    }
}

public struct DiagramActivation: Sendable, Equatable {
    public var participant: String
    public var startIndex: Int
    public var endIndex: Int

    public init(participant: String, startIndex: Int, endIndex: Int) {
        self.participant = participant
        self.startIndex = startIndex
        self.endIndex = endIndex
    }
}

public struct DiagramFragment: Sendable, Equatable {
    public var kind: String
    public var label: String
    public var startIndex: Int
    public var endIndex: Int

    public init(kind: String, label: String, startIndex: Int, endIndex: Int) {
        self.kind = kind
        self.label = label
        self.startIndex = startIndex
        self.endIndex = endIndex
    }
}

public struct DiagramSignalEvent: Sendable, Equatable {
    public var time: Double
    public var value: String

    public init(time: Double, value: String) {
        self.time = time
        self.value = value
    }
}

public struct DiagramSignal: Sendable, Equatable {
    public var name: String
    public var events: [DiagramSignalEvent]

    public init(name: String, events: [DiagramSignalEvent] = []) {
        self.name = name
        self.events = events
    }
}

public struct DiagramDocument: Sendable, Equatable {
    public var frontend: DiagramFrontend
    public var kind: DiagramKind
    public var nodes: [DiagramNode]
    public var edges: [DiagramEdge]
    public var participants: [String]
    public var messages: [DiagramMessage]
    public var fragments: [DiagramFragment]
    public var activations: [DiagramActivation]
    public var signals: [DiagramSignal]

    public init(
        frontend: DiagramFrontend,
        kind: DiagramKind,
        nodes: [DiagramNode] = [],
        edges: [DiagramEdge] = [],
        participants: [String] = [],
        messages: [DiagramMessage] = [],
        fragments: [DiagramFragment] = [],
        activations: [DiagramActivation] = [],
        signals: [DiagramSignal] = []
    ) {
        self.frontend = frontend
        self.kind = kind
        self.nodes = nodes
        self.edges = edges
        self.participants = participants
        self.messages = messages
        self.fragments = fragments
        self.activations = activations
        self.signals = signals
    }

    public var layoutFamily: DiagramLayoutFamily { kind.layoutFamily }
}
