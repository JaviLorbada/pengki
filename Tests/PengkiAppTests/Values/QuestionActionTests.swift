import SwiftUI
import Testing
@testable import PengkiApp

@Suite("What a question's yes does")
struct QuestionActionTests {
    @Test
    func `one that can come back is the main button, in the accent color and on Return`() {
        let action = QuestionAction(title: "Clean", outcome: .canComeBack)
        #expect(action.fill == Palette.action && action.role == nil && action.shortcut == .defaultAction)
    }

    @Test
    func `one that is gone for good is red, and no key presses it`() {
        let action = QuestionAction(title: "Delete", outcome: .goneForGood)
        #expect(action.fill == Palette.goneForGood && action.role == .destructive && action.shortcut == nil)
    }
}
