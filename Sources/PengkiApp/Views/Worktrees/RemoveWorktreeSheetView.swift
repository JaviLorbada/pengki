import SwiftUI

/// Asks before a worktree with more than one thing to lose goes to the Trash.
/// Return cancels.
struct RemoveWorktreeSheetView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.dismiss) private var dismiss
    let question: WorktreeQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                WholeNameView(name: self.question.title)
                    .font(.title3.weight(.semibold))
                Text(self.question.consequence)
                    .foregroundStyle(.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            if self.question.canGo {
                // Every archive is named, so the buttons stay in view under a long list.
                ScrollView {
                    WorktreeLossView(lines: self.question.lines)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 280)
                .fixedSize(horizontal: false, vertical: true)
                DevelopmentNoteView()
            }
            if let error = self.worktrees.removal.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(StatusColor.flagged.words)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                if self.worktrees.removal.isRemoving {
                    ProgressView().controlSize(.small)
                    Text("Removing…").foregroundStyle(.muted)
                }
                Spacer()
                if self.question.canGo {
                    Button(self.question.action, role: .destructive) {
                        Task {
                            await self.worktrees.remove(self.question)
                        }
                    }
                    .disabled(self.worktrees.removal.isRemoving || self.worktrees.removalBlock != nil)
                }
                Button(self.question.canGo ? "Cancel" : "OK", role: .cancel) {
                    self.worktrees.removal.clearError()
                    self.dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .buttonBorderShape(.capsule)
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 420)
        .interactiveDismissDisabled(self.worktrees.removal.isRemoving)
    }
}
