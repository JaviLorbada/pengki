import PengkiKit
import SwiftUI

struct WorktreesContentView: View {
    @Environment(ScanModel.self) private var scan
    @Environment(WorktreesViewModel.self) private var model
    @AccessibilityFocusState private var spoken: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorktreesNoticeView()
            ExtrasCardView(
                title: "Worktrees",
                note: "found through your project folders",
            ) {
                if let worktrees = scan.extras?.worktrees, !worktrees.isEmpty {
                    let largest = Double(worktrees.map(\.kilobytes).max() ?? 1)
                    VStack(spacing: 0) {
                        ForEach(worktrees) { worktree in
                            DividedRowView {
                                WorktreeRowView(worktree: worktree, largest: largest)
                                    .accessibilityFocused(self.$spoken, equals: worktree.id)
                            }
                        }
                    }
                    .listKeys(
                        "Worktrees",
                        chosen: self.model.selectedPath,
                        spoken: self.$spoken,
                        move: self.model.select,
                    )
                } else {
                    EmptyExtrasRowView(
                        text: self.scan.isLoadingWorktrees ? "Listing worktrees…" : "No worktrees found.",
                    )
                }
            }
            Text(self.isEmpty ? WorktreeWords.whereFound : self.worktrees.removalRule)
                .font(.callout)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    /// The worktrees listed, none before the first listing.
    private var worktrees: [GitWorktree] {
        self.scan.extras?.worktrees ?? []
    }

    /// Listed, and none found.
    private var isEmpty: Bool {
        !self.scan.isLoadingWorktrees && (self.scan.extras?.worktrees.isEmpty ?? false)
    }
}
