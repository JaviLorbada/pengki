import SwiftUI
import Testing
@testable import PengkiApp

/// What a card says beside its title, whole in a narrow window too.
@MainActor
@Suite("Cards' notes")
struct CardNoteTests {
    /// What the cards say, the longest first.
    nonisolated static let cards = [
        ("Xcode versions", "each keeps its own compilation cache in DerivedData"),
        ("System images", "flagged after 365 days without an emulator run"),
        ("Runtimes", "flagged after 365 days unused or with no simulators"),
        ("Worktrees", "found through your project folders"),
    ]

    private func card(_ title: String, _ note: String) -> some View {
        ExtrasCardView(title: title, note: note) {
            EmptyView()
        } accessory: {
            Button("Delete") {}.controlSize(.small)
        }
    }

    private func height(_ card: some View, width: CGFloat) -> CGFloat {
        NSHostingController(rootView: card).sizeThatFits(in: CGSize(width: width, height: 1000)).height
    }

    @Test(arguments: cards, [406, 416, 500, 652, 900])
    func `a note is whole, under the title where it doesn't fit beside it`(
        _ card: (title: String, note: String),
        width: CGFloat,
    ) throws {
        let tree = AccessibilityTree(self.card(card.title, card.note), width: width, height: 100)
        let note = try #require(tree.all.first { $0.children.isEmpty && $0.label + $0.value == card.note }).frame
        let whole = NSHostingController(rootView: Text(card.note).font(.callout))
            .sizeThatFits(in: CGSize(width: note.width + 1, height: 1000))
        #expect(abs(note.height - whole.height) <= 1, "\(note.height) of \(whole.height) points")
        #expect(note.minX >= 14 && note.maxX <= width - 14)
    }

    @Test
    func `a title line with room for its note is as tall as one without a note`() {
        #expect(self.height(self.card("Worktrees", ""), width: 406) == 34)
        #expect(self.height(self.card("Xcode versions", Self.cards[0].1), width: 900) == 34)
        #expect(self.height(self.card("Xcode versions", Self.cards[0].1), width: 406) > 34)
    }
}
