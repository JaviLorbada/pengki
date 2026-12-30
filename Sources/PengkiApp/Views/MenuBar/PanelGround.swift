import SwiftUI

/// What the menu bar panel's text sits on: the window's panel color, over the
/// glass macOS draws the panel in. The glass alone takes on what is behind
/// it, and turns the same middle gray over a white window in the dark
/// appearance as over a black one in the light: no gray text reads there, and
/// white itself is at 4.3:1. With this the glass still shows what is behind
/// it, only less. With Increase Contrast it shows nothing.
struct PanelGround: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .environment(\.isOnPanelGround, true)
            .background(Palette.panel.opacity(self.contrast == .increased ? 1 : 0.6))
    }
}

extension EnvironmentValues {
    /// Whether a view sits on the menu bar panel's ground, where muted text
    /// needs to be stronger to read.
    @Entry var isOnPanelGround = false
}

extension View {
    func panelGround() -> some View {
        modifier(PanelGround())
    }
}
