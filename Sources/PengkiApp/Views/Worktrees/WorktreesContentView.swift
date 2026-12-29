import PengkiKit
import SwiftUI

/// The worktrees, a card for each project under its name.
struct WorktreesContentView: View {
    @Environment(ScanModel.self) private var scan
    @Environment(WorktreesViewModel.self) private var model
    @Environment(\.cardWidth) private var width
    @AccessibilityFocusState private var spoken: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorktreesNoticeView()
            if self.model.worktrees.isEmpty {
                self.empty
            } else {
                let selected = self.model.current?.id
                VStack(alignment: .leading, spacing: 28) {
                    ForEach(self.model.projects.all) { project in
                        WorktreeProjectView(
                            project: project,
                            selected: selected,
                            spoken: self.$spoken,
                        )
                    }
                }
                .padding(.top, 6)
                .environment(\.extrasColumns, ExtrasColumns(width: self.width))
                .listKeys(
                    "Worktrees",
                    chosen: self.model.selectedPath,
                    spoken: self.$spoken,
                    move: self.model.select,
                )
            }
        }
        // Its minimum never follows the width it last had.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    @ViewBuilder
    private var empty: some View {
        Text(self.scan.isLoadingWorktrees ? "Listing worktrees…" : "No worktrees found.")
            .foregroundStyle(.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .card()
        if !self.scan.isLoadingWorktrees {
            Text(WorktreeWords.whereFound)
                .font(.callout)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
