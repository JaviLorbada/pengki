import PengkiKit
import SwiftUI

/// A coding agent's screen: what it keeps, part by part. Listed for a look;
/// Pengki removes none of it.
struct AgentToolView: View {
    @Environment(AgentsViewModel.self) private var agents
    @AccessibilityFocusState private var spoken: AgentPart.Kind?

    var body: some View {
        let parts = self.agents.tool?.parts ?? []
        VStack(alignment: .leading, spacing: 14) {
            ExtrasCardView(title: "What it keeps", note: "", rowCount: parts.count) {
                if parts.isEmpty {
                    EmptyExtrasRowView(text: self.agents.subtitle)
                } else {
                    let largest = Double(parts.map(\.kilobytes).max() ?? 1)
                    VStack(spacing: 0) {
                        ForEach(parts) { part in
                            DividedRowView {
                                AgentPartRowView(part: part, largest: largest)
                                    .accessibilityFocused(self.$spoken, equals: part.kind)
                            }
                        }
                    }
                    .listKeys(
                        "What it keeps",
                        chosen: self.agents.chosen,
                        spoken: self.$spoken,
                        move: self.agents.select,
                    )
                }
            }
            Text("\(ProductInfo.name) only lists these, and never touches a tool's settings, sign-ins or memory.")
                .font(.callout)
                .foregroundStyle(.muted)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }
}
