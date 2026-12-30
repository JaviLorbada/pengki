import AppKit
import SwiftUI

/// A line of the inspector for the part opened from the biggest things: on
/// the gray of a selected row in a window that isn't in front, as the item's
/// own row has the selection color.
struct OpenedLine: ViewModifier {
    let isOpened: Bool

    func body(content: Content) -> some View {
        content.environment(\.isOnOpenedLine, self.isOpened).background {
            if self.isOpened {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .unemphasizedSelectedContentBackgroundColor))
                    // Past the text, which stays in line with the others.
                    .padding(.horizontal, -8)
                    .id(OpenedLineID())
            }
        }
    }
}

/// What the inspector scrolls to: the opened line, of which there is only one.
struct OpenedLineID: Hashable {}

extension EnvironmentValues {
    /// Whether a view sits on an opened line's gray, where muted text needs
    /// to be stronger to read.
    @Entry var isOnOpenedLine = false
}

extension View {
    func openedLine(_ isOpened: Bool) -> some View {
        modifier(OpenedLine(isOpened: isOpened))
    }
}
