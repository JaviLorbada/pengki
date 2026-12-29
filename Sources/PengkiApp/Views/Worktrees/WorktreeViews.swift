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
                Button(worktree.loss == nil ? "Remove Worktree" : "Move to Trash") {
                    Task {
                        await self.worktrees.askToRemove(worktree)
                    }
                }
                .buttonStyle(.prominentAction)
                .controlSize(.large)
                .disabled(blocked != nil)
                .help(
                    Text(blocked ?? (worktree.loss == nil
                            ? "Removes it with git; the branch stays."
                            : "Asks first, and says what only it holds.")),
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

    /// The screen's subtitle and the sidebar row's help: how much, and how many
    /// hold what no branch has: "36.7 GB in 18 worktrees. 6 hold work that's
    /// nowhere else."
    static func summary(_ worktrees: [GitWorktree]) -> String {
        guard !worktrees.isEmpty else {
            return "Nothing to remove."
        }

        let size = SizeText.of(kilobytes: worktrees.reduce(0) { $0 + $1.kilobytes })
        let all = "\(size) in \(worktrees.count == 1 ? "1 worktree" : "\(worktrees.count) worktrees")."
        let losing = worktrees.count { $0.wouldLose != nil }
        return losing == 0 ? all : "\(all) \(losing == 1 ? "1 holds" : "\(losing) hold") work that's nowhere else."
    }
}
