import SwiftUI

/// What a question's yes does: the words on its button, and whether what it
/// takes can come back. The button's look and key follow from that alone, so
/// no question picks its own. docs/design.md has the rule.
struct QuestionAction: Equatable {
    enum Outcome {
        /// From the Trash, by a new build or by a new download.
        case canComeBack
        /// Nothing brings it back.
        case goneForGood
    }

    let title: String
    let outcome: Outcome

    /// The accent color, or red. An alert's colors are the system's.
    var fill: Color {
        self.outcome == .goneForGood ? Palette.goneForGood : Palette.action
    }

    /// What an alert goes by.
    var role: ButtonRole? {
        self.outcome == .goneForGood ? .destructive : nil
    }

    /// Return for the main button. What is gone for good waits for a click.
    var shortcut: KeyboardShortcut? {
        self.outcome == .goneForGood ? nil : .defaultAction
    }
}
