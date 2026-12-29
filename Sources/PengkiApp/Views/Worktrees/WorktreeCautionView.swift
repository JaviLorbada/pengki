import SwiftUI

/// What removing a worktree would lose, after the caution sign.
struct WorktreeCautionView: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.black, StatusColor.caution.color)
                // The words say it to VoiceOver.
                .accessibilityHidden(true)
            Text(self.text).foregroundStyle(.primary)
        }
    }
}
