import SwiftUI

/// The same buttons as `QuestionButtonsView`, for an alert, which macOS lays
/// out and draws itself: it takes only their roles and their keys.
struct AlertButtonsView: View {
    /// Nil when there is nothing to decide.
    let action: QuestionAction?
    var confirm: () -> Void = {}

    var body: some View {
        if let action {
            Button(action.title, role: action.role, action: self.confirm)
                .keyboardShortcut(action.shortcut)
            Button("Cancel", role: .cancel) {}
        } else {
            Button("OK", role: .cancel) {}
                .keyboardShortcut(.defaultAction)
        }
    }
}
