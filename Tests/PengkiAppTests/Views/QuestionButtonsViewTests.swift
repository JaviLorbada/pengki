import SwiftUI
import Testing
@testable import PengkiApp

/// The buttons under a question, pressed as a person would.
@MainActor
@Suite("Question buttons")
struct QuestionButtonsViewTests {
    /// Which of the buttons were pressed, in order.
    private final class Presses {
        var names: [String] = []
    }

    private static let main = QuestionAction(title: "Move to Trash", outcome: .canComeBack)
    private static let forGood = QuestionAction(title: "Delete", outcome: .goneForGood)

    private func buttons(_ action: QuestionAction?, _ presses: Presses, canConfirm: Bool = true) -> some View {
        QuestionButtonsView(
            action: action,
            canConfirm: canConfirm,
            close: { presses.names.append("close") },
            confirm: { presses.names.append("confirm") },
        )
        .frame(width: 380)
    }

    /// What `key` presses in a window with nothing but the buttons.
    private func pressed(_ key: KeyboardWindow.Key, _ action: QuestionAction?, canConfirm: Bool = true) -> [String] {
        let presses = Presses()
        let window = KeyboardWindow(self.buttons(action, presses, canConfirm: canConfirm), width: 400, height: 60)
        defer { window.close() }
        window.press(key)
        return presses.names
    }

    @Test
    func `Return presses the main button, never one that is gone for good`() {
        #expect(self.pressed(.returnKey, Self.main) == ["confirm"])
        #expect(self.pressed(.returnKey, Self.main, canConfirm: false).isEmpty)
        #expect(self.pressed(.returnKey, Self.forGood).isEmpty)
        #expect(self.pressed(.returnKey, nil) == ["close"])
    }

    @Test
    func `Escape presses Cancel, whatever the action does`() {
        #expect(self.pressed(.escape, Self.main) == ["close"])
        #expect(self.pressed(.escape, Self.forGood) == ["close"])
    }

    @Test(arguments: [QuestionAction.Outcome.canComeBack, .goneForGood])
    func `VoiceOver reads Cancel first, on the left, then the action`(outcome: QuestionAction.Outcome) throws {
        let action = QuestionAction(title: "Remove", outcome: outcome)
        let presses = Presses()
        let tree = AccessibilityTree(self.buttons(action, presses), width: 400, height: 60)
        let found = tree.all.filter { $0.role == "AXButton" }
        #expect(found.map { "\($0.label)\($0.title)" } == ["Cancel", action.title])
        try #require(found.count == 2)
        #expect(found[0].frame.maxX < found[1].frame.minX)
        found[1].press()
        #expect(presses.names == ["confirm"])
    }

    @Test
    func `with nothing to decide there is only OK`() {
        let tree = AccessibilityTree(self.buttons(nil, Presses()), width: 400, height: 60)
        #expect(tree.all.filter { $0.role == "AXButton" }.map { "\($0.label)\($0.title)" } == ["OK"])
    }
}
