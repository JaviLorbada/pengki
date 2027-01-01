import PengkiKit
import SwiftUI

/// A worktree: its branch, when it was last committed to, what removing it
/// would lose, its size and Remove. No name or loss is cut: the row is taller.
struct WorktreeRowView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.extrasColumns) private var columns
    let worktree: GitWorktree
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                WholeNameView(name: self.worktree.title).fontWeight(.medium)
                self.caption
                    // As tall with a badge as without, so every name sits on
                    // the same line.
                    .frame(minHeight: 15)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
            Button("Remove") {
                Task {
                    await self.worktrees.askToRemove(self.worktree)
                }
            }
            .disabled(self.worktrees.removalBlock != nil)
            .help(Text(self.worktrees.removalBlock ?? "Remove Worktree"))
            .controlSize(.small)
            .rowControl()
            .fixedSize()
            .frame(width: 68, alignment: .trailing)
        }
        .selectableRow(
            selected: self.isSelected,
            label: self.worktree.accessibilityLabel(staleDays: self.worktrees.staleDays),
            // 48 points with one line of each.
            padding: 7,
        ) {
            self.worktrees.select(self.worktree)
        }
    }

    /// When it was last committed to, then what would be lost. Without room for
    /// both, what would be lost stays, and the inspector has the date.
    private var caption: some View {
        let loss = self.worktree.loss
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            if loss == nil || self.columns.showsDate {
                let commit = WorktreeCommit(self.worktree)
                let text = commit.text(staleDays: self.worktrees.staleDays)
                if commit.isOld(staleDays: self.worktrees.staleDays) {
                    BadgeView(text: text, status: .flagged).fixedSize()
                } else {
                    Text(text).foregroundStyle(.muted).fixedSize()
                }
            }
            if let loss {
                WorktreeCautionView(text: loss).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.caption)
    }
}
