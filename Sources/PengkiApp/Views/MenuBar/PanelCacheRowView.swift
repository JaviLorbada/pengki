import PengkiKit
import SwiftUI

/// A cache in the menu bar panel: a tick, its name and its size. One a clean
/// took all of has a dot and says "Cleaned", and opens in the window. The whole
/// row ticks, or opens, and is highlighted under the pointer as the panel's menu
/// items are.
struct PanelCacheRowView: View {
    let cache: PanelCache
    let toggle: () -> Void
    let open: () -> Void

    var body: some View {
        Group {
            switch self.cache.state {
            case let .box(isOn):
                Toggle(isOn: Binding(get: { isOn }, set: { _ in self.toggle() })) {
                    self.label
                }
                .toggleStyle(PanelTickStyle(color: Palette.color(self.cache.family)))
            case .cleaned:
                self.opening
            }
        }
        .font(.callout)
        // The highlight reaches past the text above and below, as a menu's does.
        .padding(.horizontal, -PanelMenuItemStyle.inset)
    }

    private var opening: some View {
        Button(action: self.open) {
            HStack(spacing: PanelTickStyle.spacing) {
                DotView(color: Palette.color(self.cache.family))
                    .frame(width: PanelTickStyle.side)
                self.label
            }
        }
        .buttonStyle(PanelMenuItemStyle(dimsWhenDisabled: false))
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(self.cache.family.name)
                .lineLimit(1)
                .foregroundStyle(self.style(isQuiet: self.cache.state == .cleaned))
            Spacer(minLength: 6)
            if self.cache.state == .cleaned {
                self.cleaned
            } else {
                // The sizes that count are in the text's color, the rest muted.
                Text(self.cache.kilobytes.map { SizeText.of(kilobytes: $0) } ?? "–")
                    .monospacedDigit()
                    .fixedSize()
                    .foregroundStyle(self.style(isQuiet: self.cache.state != .box(isOn: true)))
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

    /// At the row's end, as "In Trash" is in the window.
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
