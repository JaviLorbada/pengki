import SwiftUI

/// The colors a badge draws in: its words and symbol, the tint under them
/// and, with Increase Contrast, an edge around it.
///
/// The words are its color mixed toward black, or white in the dark: the
/// color itself on its tint is about 2:1 for orange and 3:1 for blue. On a
/// selected row they turn white on a darker patch of the selection color: a
/// light patch, or the tint, would drop them below 4.5:1.
struct BadgeColors {
    let text: Color
    let fill: Color
    /// Nil without Increase Contrast, where the tint alone draws the badge.
    let edge: Color?

    init(_ color: Color, scheme: ColorScheme, contrast: ColorSchemeContrast, onSelection: Bool) {
        let increased = contrast == .increased
        if onSelection {
            self.text = .white
            self.fill = .black.opacity(increased ? 0.4 : 0.2)
            self.edge = increased ? .white : nil
        } else {
            self.text = color.mix(with: scheme == .dark ? .white : .black, by: increased ? 0.65 : 0.5, in: .device)
            self.fill = color.opacity(increased ? 0.2 : 0.14)
            self.edge = increased ? color : nil
        }
    }
}
