import SwiftUI

/// The buttons at the foot of every sheet that asks something: a gray Cancel,
/// which Escape presses, then the action, in the accent color and on Return,
/// or in red and only for a click. A sheet with nothing to decide has only OK.
struct QuestionButtonsView: View {
    /// Nil when there is nothing to decide.
    let action: QuestionAction?
    /// "Removing…" while the action runs; nil otherwise.
    var progress: String?
    var canCancel = true
    var canConfirm = true
    /// Closes the sheet: Cancel's, and OK's.
    let close: () -> Void
    var confirm: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            if let progress {
                ProgressView().controlSize(.small)
                Text(progress).foregroundStyle(.muted)
            }
            Spacer()
            if let action {
                Button("Cancel", role: .cancel, action: self.close)
                    .keyboardShortcut(.cancelAction)
                    .disabled(!self.canCancel)
                Button(action.title, role: action.role, action: self.confirm)
                    .buttonStyle(ProminentActionStyle(fill: action.fill))
                    .keyboardShortcut(action.shortcut)
                    .disabled(!self.canConfirm)
            } else {
                Button("OK", action: self.close)
                    .buttonStyle(.prominentAction)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }
}
