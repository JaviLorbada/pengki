import SwiftUI

/// When something was last used, "used 3 weeks ago", on a label whose color
/// says at a glance what the rest of the app's colors say: active while in
/// use now, as a booted simulator; nothing to flag; or flagged once unused,
/// as runtimes and simulators are. The words say it too, for anyone the
/// colors don't reach.
struct LastUseBadgeView: View {
    let text: String
    let recency: Recency

    var body: some View {
        BadgeView(text: self.text, status: self.status)
    }

    private var status: StatusColor {
        switch self.recency {
        case .inUse:
            .active
        case .recent:
            .neutral
        case .unused:
            .flagged
        }
    }
}
