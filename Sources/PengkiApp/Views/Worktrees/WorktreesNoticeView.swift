import SwiftUI

/// Above the list, the worktrees moved to the Trash, with Put Back, the one
/// being removed, and what went wrong last. Nothing when there is none of them.
struct WorktreesNoticeView: View {
    @Environment(WorktreesViewModel.self) private var worktrees

    var body: some View {
        if let text = self.worktrees.trashedText {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                WholeNameView(name: text)
                    .foregroundStyle(.muted)
                Button("Put Back") {
                    Task {
                        await self.worktrees.putBack()
                    }
                }
                .buttonStyle(.link)
                .disabled(self.worktrees.removalBlock != nil)
                .help(Text(self.worktrees.removalBlock ?? "Put Back"))
            }
            .font(.callout)
        }
        if let name = self.worktrees.removing {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                WholeNameView(name: "Removing \(name)…").foregroundStyle(.muted)
            }
            .font(.callout)
        }
        if let problem = self.worktrees.problem {
            Label(problem, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(StatusColor.flagged.words)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
