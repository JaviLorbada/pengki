import PengkiKit
import SwiftUI

/// A project's name and what its worktrees take, over a card with them.
struct WorktreeProjectView: View {
    let project: WorktreeProject
    /// Whether the header names it, as the only one shown.
    let isNamed: Bool
    /// The selected worktree, by its path.
    let selected: String?
    let spoken: AccessibilityFocusState<String?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !self.isNamed {
                self.heading
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
            }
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

    /// On one line while both fit there whole; otherwise the note goes under
    /// the name, which takes as many lines as it needs.
    private var heading: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                self.name
                self.note
            }
            .fixedSize()
            VStack(alignment: .leading, spacing: 3) {
                self.name
                self.note
            }
        }
    }

    private var name: some View {
        WholeNameView(name: self.project.name).font(.headline.weight(.bold))
    }

    private var note: some View {
        Text(self.project.note).font(.callout).foregroundStyle(.muted)
    }
}
