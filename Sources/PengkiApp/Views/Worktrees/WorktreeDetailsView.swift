import PengkiKit
import SwiftUI

/// What the inspector says about one worktree.
struct WorktreeDetailsView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan
    let worktree: GitWorktree

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EyebrowView(text: "Worktree of \(self.worktree.repositoryName)")
                // A long name goes on under it, not under the inspector's toggle.
                .padding(.trailing, 58)
            WholeNameView(name: self.worktree.title).font(.title3.weight(.semibold))
            Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
            if self.worktree.loss != nil {
                InspectorSectionView(self.worktree.lossHeading) {
                    if let loss = self.worktree.lossBesideIgnoredFiles {
                        WorktreeCautionView(text: loss)
                    }
                    if let files = self.worktree.ignored {
                        WorktreeCautionView(text: files.title)
                        Text(files.names.joined(separator: "\n"))
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }
            InspectorSectionView("What happens") {
                Text(self.worktree.whatHappens)
            }
            InspectorSectionView("Last commit") {
                Text(WorktreeCommit(self.worktree).detail)
            }
            InspectorSectionView("Where") {
                Text(self.scan.tilde(self.worktree.path))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                Button("Reveal in Finder") {
                    self.worktrees.reveal(self.worktree)
                }
                .buttonStyle(.link)
                // The section's muted would gray it.
                .foregroundStyle(.link)
            }
            if self.worktree.showsCommand {
                InspectorSectionView("Runs") {
                    Text(self.worktrees.removalCommand(for: self.worktree))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
