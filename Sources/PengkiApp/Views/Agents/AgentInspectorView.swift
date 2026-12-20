import PengkiKit
import SwiftUI

/// The inspector on a coding agent's screen: the selected part and its size.
struct AgentInspectorView: View {
    @Environment(AgentsViewModel.self) private var agents

    var body: some View {
        if let part = agents.current {
            ContentUnavailableView(
                part.kind.title,
                systemImage: part.kind.symbol,
                description: Text(SizeText.of(kilobytes: part.kilobytes)),
            )
        } else {
            ContentUnavailableView("Nothing here", systemImage: "sparkles", description: Text(self.agents.subtitle))
        }
    }
}
