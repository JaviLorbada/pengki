import SwiftUI

/// When something was last used, "used 3 weeks ago", on a label whose color
/// says how recently: red in use now, orange this week, yellow lately, and
/// green once unused. The words say it too, for anyone the colors don't reach.
struct LastUseBadgeView: View {
    let text: String
    let recency: Recency

    var body: some View {
        BadgeView(text: self.text, color: self.color)
    }

    private var color: Color {
        switch self.recency {
        case .inUse:
            .red
        case .thisWeek:
            .orange
        case .lately:
            .yellow
        case .unused:
            .green
        }
    }
}
