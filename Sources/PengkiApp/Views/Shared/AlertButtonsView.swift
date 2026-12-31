import SwiftUI

/// The same buttons as `QuestionButtonsView`, for an alert, which macOS lays
/// out and draws itself: it takes only their roles and their keys.
struct AlertButtonsView: View {
    /// Nil when there is nothing to decide.
    let action: QuestionAction?
    /// Another way on, such as Show All: gray, and on no key.
    var other: (title: String, choose: () -> Void)?
    var confirm: () -> Void = {}

    var body: some View {
        if let action {
            Button(action.title, role: action.role, action: self.confirm)
                .keyboardShortcut(action.shortcut)
        } else {
            Button("OK", role: .cancel) {}
                .keyboardShortcut(.defaultAction)
        }
        if let other {
            Button(other.title, action: other.choose)
        }
        if self.action != nil {
            Button("Cancel", role: .cancel) {}
        }
    }
}
