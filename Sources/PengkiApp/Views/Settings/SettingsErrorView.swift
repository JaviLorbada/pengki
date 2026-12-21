import SwiftUI

/// Why macOS refused a change made in Settings, under what it was made with.
struct SettingsErrorView: View {
    let text: String

    var body: some View {
        Label(self.text, systemImage: "exclamationmark.triangle")
            .font(.callout)
            .foregroundStyle(StatusColor.flagged.color)
            .fixedSize(horizontal: false, vertical: true)
    }
}
