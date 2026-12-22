import PengkiKit
import SwiftUI

/// One part of what a coding agent keeps, with its folders and size.
struct AgentPartRowView: View {
    @Environment(AgentsViewModel.self) private var agents
    @Environment(\.extrasColumns) private var columns
    let part: AgentPart
    let largest: Double

    var body: some View {
        let size = SizeText.of(kilobytes: self.part.kilobytes)
        HStack(spacing: 12) {
            DotView(color: StatusColor.neutral.color)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.part.kind.title).fontWeight(.medium).lineLimit(1).layoutPriority(1)
                Text(self.part.paths.count == 1 ? "1 folder" : "\(self.part.paths.count) folders")
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            if self.columns.showsBar {
                ThinBarView(
                    fraction: Double(self.part.kilobytes) / max(self.largest, 1),
                    color: StatusColor.neutral.color,
                )
                .frame(width: 100)
            }
            Text(size)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
        }
        .selectableRow(
            selected: self.agents.current?.kind == self.part.kind,
            label: "\(self.part.kind.title), \(size)",
            isStop: false,
        ) {
            self.agents.select(self.part)
        }
    }
}
