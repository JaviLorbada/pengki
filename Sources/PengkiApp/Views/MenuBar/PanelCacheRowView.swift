import PengkiKit
import SwiftUI

/// A cache in the menu bar panel: its color, its name, and its size or, once
/// a clean took all of it, "Cleaned". The whole row opens it in the window,
/// and is highlighted under the pointer as the panel's menu items are.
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
                .foregroundStyle(self.style(isQuiet: self.cache.state == .cleaned))
                .accessibilityLabel(self.cache.entry.spokenName)
            Spacer(minLength: 6)
            if self.cache.state == .cleaned {
                self.cleaned
            } else {
                Text(self.cache.kilobytes.map { SizeText.of(kilobytes: $0) } ?? "–")
                    .monospacedDigit()
                    .fixedSize()
                    .foregroundStyle(.muted)
            }
        }
        .frame(height: 16)
    }

    /// The text's color by its name: over the panel's material `.foreground`
    /// is the system's, vibrant, and as gray as the sizes in the light
    /// appearance.
    private func style(isQuiet: Bool) -> AnyShapeStyle {
        isQuiet ? AnyShapeStyle(.muted) : AnyShapeStyle(Color(nsColor: Palette.menuBarTextColor))
    }

    /// At the row's end, as "In Trash" is in the window: a check in front
    /// would be one more green mark beside Homebrew's.
    private var cleaned: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .bold))
                .accessibilityHidden(true)
            Text("Cleaned")
        }
        .fixedSize()
        .foregroundStyle(StatusColor.done.words)
    }
}
