import SwiftUI

/// Above the list, the worktree git is removing, and what went wrong with the
/// last one. Nothing when there is neither.
struct WorktreesNoticeView: View {
    @Environment(WorktreesViewModel.self) private var worktrees

    var body: some View {
        if let name = self.worktrees.removing {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Removing \(name)…").foregroundStyle(.muted)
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
