import SwiftUI

/// Under an inspector line's name: when its part was last used, on a label
/// whose color says how recently, "project gone" on an unused one, or a day
/// in plain words when there is no date to color.
struct PartStatusView: View {
    let status: String
    let recency: Recency?

    var body: some View {
        if let recency {
            LastUseBadgeView(text: self.status, recency: recency)
        } else {
            Text(self.status)
                .font(.caption)
                .foregroundStyle(.muted)
                .lineLimit(1)
        }
    }
}
