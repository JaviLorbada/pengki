import PengkiKit
import SwiftUI

/// The alert before a worktree with nothing to lose, or one thing, goes.
/// Return removes only the first. One that can't go gets the reason and OK.
struct WorktreeAlertModifier: ViewModifier {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan

    func body(content: Content) -> some View {
        content.alert(
            self.worktrees.alert?.title ?? "",
            isPresented: Binding(
                get: { self.worktrees.alert != nil },
                set: {
                    if !$0 {
                        self.worktrees.dismissAlert()
                    }
                },
            ),
            presenting: self.worktrees.alert,
        ) { question in
            if !question.canGo {
                Button("OK", role: .cancel) {}
            } else if question.loss.isNothing {
                Button("Cancel", role: .cancel) {}
                self.button(question).keyboardShortcut(.defaultAction)
            } else {
                self.button(question)
                Button("Cancel", role: .cancel) {}
                    .keyboardShortcut(.defaultAction)
            }
        } message: { question in
            let note = question.canGo ? self.scan.developmentNote : nil
            Text([question.text, note].compactMap(\.self).joined(separator: "\n\n"))
        }
    }

    private func button(_ question: WorktreeQuestion) -> some View {
        Button(question.action, role: question.loss.isNothing ? nil : .destructive) {
            Task {
                await self.worktrees.confirm(question)
            }
        }
    }
}
