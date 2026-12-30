import SwiftUI

/// The color of a status's words when no badge is under them: "144 days
/// unused" beside a size, "In Trash" at the end of a row. The status's own
/// color is about 2:1 on the light panels, for orange and green alike, so
/// there they take the darker one a badge's words have. In the dark it reads
/// as it is. On a selected row they turn white, as a badge's do.
struct StatusWordsStyle: ShapeStyle {
    let color: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let increased = environment.colorSchemeContrast == .increased
        if environment.backgroundProminence == .increased {
            return .white
        }
        return environment.colorScheme == .dark && !increased
            ? self.color
            : self.color.words(in: environment.colorScheme, increasedContrast: increased)
    }
}

extension StatusColor {
    /// What its words are drawn in outside a badge. `color` is for marks.
    var words: StatusWordsStyle {
        StatusWordsStyle(color: self.color)
    }
}

extension Color {
    /// The color mixed toward black, or white in the dark, for words to read
    /// at 4.5:1 or more, and at 7:1 with Increase Contrast.
    func words(in scheme: ColorScheme, increasedContrast: Bool) -> Color {
        self.mix(with: scheme == .dark ? .white : .black, by: increasedContrast ? 0.65 : 0.5, in: .device)
    }
}
