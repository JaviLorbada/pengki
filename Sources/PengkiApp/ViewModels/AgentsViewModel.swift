import Observation
import PengkiKit

/// A coding agent's screen: the tool the sidebar picked and the part
/// selected on it. Each tool keeps its own selection.
@MainActor
@Observable
final class AgentsViewModel {
    /// The part selected on each tool's screen, by the tool's name.
    private(set) var selectedKinds: [String: AgentPart.Kind] = [:]
    private let window: any Navigation
    private let scan: any Listings

    init(window: any Navigation, scan: any Listings) {
        self.window = window
        self.scan = scan
    }

    /// The tool on show, if the last scan found it.
    var tool: AgentTool? {
        guard case let .agentTool(name) = self.window.screen else {
            return nil
        }

        return self.scan.agents?.first { $0.name == name }
    }

    /// The part selected on the tool's screen, or else its largest.
    var current: AgentPart? {
        guard let tool else {
            return nil
        }

        return tool.parts.first { $0.kind == self.chosen } ?? tool.parts.first
    }

    /// The part chosen on the tool's screen, if any.
    var chosen: AgentPart.Kind? {
        self.tool.flatMap { self.selectedKinds[$0.name] }
    }

    /// Selects `part` on the tool's screen.
    func select(_ part: AgentPart) {
        guard let tool else {
            return
        }

        self.selectedKinds[tool.name] = part.kind
    }

    /// Selects the part above or below the one shown, as an arrow key does,
    /// and gives its kind, for the list to scroll to.
    func select(_ move: RowMove) -> AgentPart.Kind? {
        guard let part = move.row(in: self.tool?.parts ?? [], from: self.current?.id) else {
            return nil
        }

        self.select(part)
        return part.id
    }

    /// What the screen says under the tool's name.
    var subtitle: String {
        if let tool {
            return "\(tool.summary). \(ProductInfo.name) only lists them."
        }
        return self.scan.isLoadingAgents ? "Listing…" : "Not found in the last scan."
    }
}
