import PengkiKit
import SwiftUI

/// A cache in the menu bar panel: its color, its name and its size. The whole
/// row opens it in the window, and is highlighted under the pointer as the
/// panel's menu items are.
struct PanelCacheRowView: View {
    let cache: PanelCache
    let open: () -> Void

    var body: some View {
        self.opening
            .font(.callout)
            // The highlight reaches past the text above and below, as a menu's does.
            .padding(.horizontal, -PanelMenuItemStyle.inset)
    }

    private var opening: some View {
        Button(action: self.open) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    DotView(color: Palette.color(self.cache.entry.family))
                    self.label
                }
                if let detail = self.cache.entry.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.muted)
                        .padding(.leading, 16)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PanelMenuItemStyle())
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(self.cache.entry.name)
                .lineLimit(1)
                .accessibilityLabel(self.cache.entry.spokenName)
            Spacer(minLength: 6)
            Text(self.cache.kilobytes.map { SizeText.of(kilobytes: $0) } ?? "–")
                .monospacedDigit()
                .fixedSize()
                .foregroundStyle(.muted)
        }
        .frame(height: 16)
    }
}
