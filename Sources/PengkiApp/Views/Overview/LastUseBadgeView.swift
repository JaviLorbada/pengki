import SwiftUI

/// When something was last used, "used 3 weeks ago", on a label whose color
/// says at a glance what the rest of the app's colors say: blue in use now,
/// as a booted simulator; gray with nothing to flag; orange once unused, as
/// flagged runtimes and simulators. The words say it too, for anyone the
/// colors don't reach.
struct LastUseBadgeView: View {
    let text: String
    let recency: Recency

    var body: some View {
        BadgeView(text: self.text, color: self.color)
    }

    private var color: Color {
        switch self.recency {
        case .inUse:
            .accentColor
        case .recent:
            .gray
        case .unused:
            .orange
        }
    }
}
