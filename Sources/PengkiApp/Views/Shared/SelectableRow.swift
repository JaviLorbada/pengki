import SwiftUI

/// A row of a listing screen: selected by a click or by VoiceOver's Select,
/// and drawn selected as a table row is. The keyboard selects it through
/// its list's `listKeys`: the list is the Tab stop, not the row.
struct SelectableRow: ViewModifier {
    let isSelected: Bool
    /// What VoiceOver reads for the row.
    let label: String
    /// Around what it says, when that takes several lines; one line has more.
    let padding: CGFloat
    let select: @MainActor () -> Void

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, self.padding)
            .frame(minHeight: 40)
            .fixedSize(horizontal: false, vertical: true)
            .tableRowSelection(self.isSelected)
            .contentShape(Rectangle())
            .onTapGesture { self.select() }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(self.label)
            .accessibilityAddTraits(self.isSelected ? .isSelected : [])
            .accessibilityAction(named: "Select") { self.select() }
    }
}

extension View {
    func selectableRow(
        selected: Bool,
        label: String,
        padding: CGFloat = 8,
        select: @escaping @MainActor () -> Void,
    ) -> some View {
        modifier(SelectableRow(isSelected: selected, label: label, padding: padding, select: select))
    }
}
