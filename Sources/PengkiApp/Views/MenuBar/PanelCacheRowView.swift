import PengkiKit
import SwiftUI

/// A cache in the menu bar panel: its color, its name and its size. The whole
/// row opens it in the window, and is highlighted under the pointer as the
/// panel's menu items are.
struct PanelCacheRowView: View {
    let family: Family
    /// Nil until something is known of it.
    let kilobytes: Int64?
    let open: () -> Void

    var body: some View {
        Button(action: self.open) {
            HStack(spacing: 8) {
                DotView(color: Palette.color(self.family))
                Text(self.family.name)
                Spacer()
                Text(self.kilobytes.map { SizeText.of(kilobytes: $0) } ?? "–")
                    .monospacedDigit()
                    .foregroundStyle(.muted)
            }
            .frame(height: 16)
        }
        .buttonStyle(PanelMenuItemStyle())
        .font(.callout)
        // The highlight reaches past the text above and below, as a menu's does.
        .padding(.horizontal, -PanelMenuItemStyle.inset)
    }
}
