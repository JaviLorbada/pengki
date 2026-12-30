import SwiftUI

/// How the header's menu of projects is drawn. As a symbol it looks on while
/// the list shows one project alone, in a selected row's colors.
enum ProjectMenuLook {
    case plain
    case isOn
    /// On, in a window behind others.
    case isOnBehind

    init(isChosen: Bool, isNamed: Bool, appearsActive: Bool) {
        // With words, the menu says which project it shows.
        self = !isChosen || isNamed ? .plain : appearsActive ? .isOn : .isOnBehind
    }

    /// The glass's; nil for none.
    var tint: Color? {
        switch self {
        case .plain:
            nil
        case .isOn:
            Palette.action
        case .isOnBehind:
            Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
        }
    }

    var symbol: Color {
        self == .isOn ? .white : .primary
    }
}
