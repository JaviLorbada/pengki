import SwiftUI

/// The sign at the start of a line in the question before a clean: muted for
/// what comes after, or yellow with a black mark for what needs care. The
/// words beside it say the same, so VoiceOver skips it.
struct CleanSignView: View {
    let symbol: String
    let isCaution: Bool

    var body: some View {
        Group {
            if self.isCaution {
                Image(systemName: self.symbol)
                    .foregroundStyle(.black, StatusColor.caution.color)
            } else {
                Image(systemName: self.symbol)
                    .foregroundStyle(.muted)
            }
        }
        .frame(width: 20, height: 16)
        .accessibilityHidden(true)
    }
}
