import AppKit

/// A project's name in the header's menu, and the room it takes there whole.
struct ProjectMenuName {
    let text: String
    /// What is around it in the menu.
    let padding: CGFloat = 14
    let spacing: CGFloat = 6
    let chevronWidth: CGFloat = 12

    init(_ text: String) {
        self.text = text
    }

    /// The menu's, with the whole name in it.
    var width: CGFloat {
        let font = NSFont.preferredFont(forTextStyle: .body)
        let name = NSAttributedString(string: self.text, attributes: [.font: font]).size().width
        return ceil(name) + self.spacing + self.chevronWidth + 2 * self.padding
    }
}
