import PengkiKit
import SwiftUI

/// The alert before a worktree with nothing to lose, or one thing, goes.
/// One that can't go gets the reason and OK.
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
            AlertButtonsView(action: question.action) {
                Task {
                    await self.worktrees.confirm(question)
                }
            }
        } message: { question in
            let note = question.canGo ? self.scan.developmentNote : nil
            Text([question.text, note].compactMap(\.self).joined(separator: "\n\n"))
        }
    }
}
