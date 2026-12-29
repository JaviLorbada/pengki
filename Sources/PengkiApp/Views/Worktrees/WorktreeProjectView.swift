import PengkiKit
import SwiftUI

/// A project's name and what its worktrees take, over a card with them.
struct WorktreeProjectView: View {
    let project: WorktreeProject
    /// The selected worktree, by its path.
    let selected: String?
    let spoken: AccessibilityFocusState<String?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.project.name).font(.headline.weight(.bold)).truncationMode(.middle)
                Text(self.project.note).font(.callout).foregroundStyle(.muted).layoutPriority(1)
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(self.project.worktrees) { worktree in
                    DividedRowView(isFirst: worktree.id == self.project.worktrees.first?.id) {
                        WorktreeRowView(worktree: worktree, isSelected: worktree.id == self.selected)
                            .accessibilityFocused(self.spoken, equals: worktree.id)
                    }
                }
            }
            // A selected row's color follows the card's corners.
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .card()
        }
    }
}
