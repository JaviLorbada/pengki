import SwiftUI

/// A name in a list, never cut: it takes as many lines as it needs. VoiceOver
/// reads it as it is written.
struct WholeNameView: View {
    let name: String

    var body: some View {
        Text(BreakableName(self.name).text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(self.name)
    }
}
