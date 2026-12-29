import PengkiKit
import SwiftUI

struct WorktreeRowView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.extrasColumns) private var columns
    let worktree: GitWorktree
    let largest: Double

    var body: some View {
        let badge = self.worktree.badge(staleDays: self.worktrees.staleDays)
        let selected = self.window.screen == .worktrees && self.worktrees.current?.id == self.worktree.id
        let tint = StatusColor(self.worktree).color
        HStack(spacing: 12) {
            DotView(color: tint)
            RowWordsView(name: self.worktree.name) {
                if let badge {
                    BadgeView(text: badge, status: .flagged).help(badge).rowReason()
                }
                if self.worktree.wouldLose == nil || badge != nil {
                    RowDetailView(text: self.worktree.caption)
                } else {
                    // What only it has is what the row is there to say.
                    Text(self.worktree.caption).font(.caption).foregroundStyle(.muted).rowReason()
                }
            }
            if self.columns.showsDate {
                Text(self.worktree.lastCommitText)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 140, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: Double(self.worktree.kilobytes) / max(self.largest, 1), color: tint)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
            Group {
                if self.columns == .compact {
                    Button("Remove Worktree", systemImage: "trash") {
                        self.askToRemove()
                    }
                    .labelStyle(.iconOnly)
                } else {
                    Button("Remove Worktree") {
                        self.askToRemove()
                    }
                }
            }
            .disabled(self.worktrees.removalBlock != nil)
            .help(Text(self.worktrees.removalBlock ?? "Remove Worktree"))
            .controlSize(.small)
            .rowControl()
            .frame(width: self.columns == .compact ? 28 : 128, alignment: .trailing)
        }
        .selectableRow(
            selected: selected,
            label: self.worktree.accessibilityLabel(staleDays: self.worktrees.staleDays),
        ) {
            self.worktrees.select(self.worktree)
        }
    }

    private func askToRemove() {
        Task {
            await self.worktrees.askToRemove(self.worktree)
        }
    }
}
