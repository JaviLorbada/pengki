import PengkiKit
import SwiftUI

// The git worktrees found through the project folders: those of the
// repositories in them, and those in a folder of worktrees. Pengki lists
// them all and removes one only when asked: with git's own `worktree remove`
// when nothing in it would be lost, otherwise to the Trash.

struct WorktreesView: View {
    var body: some View {
        ScrollView { WorktreesContentView() }
    }
}

struct WorktreeInspectorView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let worktree = worktrees.current {
            // Scrolls, so the column never asks the window for the height of its text.
            ScrollView {
                WorktreeDetailsView(worktree: worktree)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                let blocked = self.worktrees.removalBlock
                Button("Remove Worktree") {
                    Task {
                        await self.worktrees.askToRemove(worktree)
                    }
                }
                .buttonStyle(.prominentAction)
                .controlSize(.large)
                .disabled(blocked != nil)
                .help(
                    Text(blocked ?? (worktree.wouldLose == nil
                            ? "Removes it with git; the branch stays."
                            : "Says what would be lost, then moves it to the Trash.")),
                )
                .frame(maxWidth: .infinity)
                .padding(18)
            }
        } else {
            ContentUnavailableView(
                "No worktree",
                systemImage: "arrow.triangle.branch",
                description: Text(self.scan.isLoadingWorktrees ? "Listing worktrees…" : "No worktrees found."),
            )
        }
    }
}

enum WorktreeWords {
    /// Where worktrees are found, said under the list when none were.
    static let whereFound = "Worktrees show through their repositories in your project folders, wherever they "
        + "live. If a tool keeps its worktrees in a folder of its own, add that folder in Settings > Folders."

    /// The screen's subtitle and the sidebar row's help: those with nothing to
    /// lose, then the others: "1.2 GB in 2 worktrees with nothing to lose. 1.9 GB
    /// in 3 more." With none, the list itself says so.
    static func summary(_ worktrees: [GitWorktree]) -> String {
        let removable = worktrees.filter { $0.wouldLose == nil }
        let others = worktrees.filter { $0.wouldLose != nil }
        switch (removable.isEmpty, others.isEmpty) {
        case (true, true):
            return "Nothing to remove."
        case (true, false):
            return "\(self.size(others)) in \(self.count(others)). "
                + "\(others.count == 1 ? "It has" : "They have") something to lose."
        case (false, true):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose."
        case (false, false):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose. "
                + "\(self.size(others)) in \(others.count) more."
        }
    }

    private static func size(_ worktrees: [GitWorktree]) -> String {
        SizeText.of(kilobytes: worktrees.reduce(0) { $0 + $1.kilobytes })
    }

    private static func count(_ worktrees: [GitWorktree]) -> String {
        worktrees.count == 1 ? "1 worktree" : "\(worktrees.count) worktrees"
    }
}
