import PengkiKit
import SwiftUI

/// What the inspector says about one worktree.
struct WorktreeDetailsView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan
    let worktree: GitWorktree

    var body: some View {
        let losesNothing = self.worktree.wouldLose == nil
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: StatusColor(self.worktree).color)
                EyebrowView(text: "Git worktree")
            }
            Text(self.worktree.name).font(.title3.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(losesNothing ? "nothing to lose" : "something to lose")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(losesNothing ? AnyShapeStyle(StatusColor.flagged.words) : AnyShapeStyle(.muted))
            }
            InspectorSectionView("Repository") {
                Text("\(self.worktree.repositoryName), " + (self.worktree.branch.map { "branch \($0)" } ?? "detached"))
                Text(self.scan.tilde(self.worktree.repository))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
            InspectorSectionView("Where") {
                Text(self.scan.tilde(self.worktree.path))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                Button("Reveal in Finder") {
                    self.worktrees.reveal(self.worktree)
                }
                .buttonStyle(.link)
            }
            InspectorSectionView("What happens") {
                Text(self.worktree.whatHappens)
            }
            if let ignored = self.worktree.ignoredFilesList {
                InspectorSectionView("Files git ignores") {
                    Text(ignored)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
            if self.worktree.showsCommand {
                InspectorSectionView("Runs") {
                    Text(self.scan.policy.map { self.worktree.removalCommand(policy: $0) } ?? "")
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
