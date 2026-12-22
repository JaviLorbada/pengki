import SwiftUI

/// A row of a listing screen: selected by a click or by VoiceOver's Select,
/// and drawn selected as a table row is. In a list with `listKeys` the list
/// is the Tab stop and the arrows select; elsewhere the row is a stop of its
/// own, and Space selects it.
struct SelectableRow: ViewModifier {
    let isSelected: Bool
    /// What VoiceOver reads for the row.
    let label: String
    /// Whether the row is a Tab stop of its own, not part of a list's.
    let isStop: Bool
    let select: @MainActor () -> Void

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .frame(height: 40)
            .tableRowSelection(self.isSelected)
            .contentShape(Rectangle())
            .onTapGesture { self.select() }
            .keyboardStop(self.isStop) { self.select() }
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
        isStop: Bool = true,
        select: @escaping @MainActor () -> Void,
    ) -> some View {
        modifier(SelectableRow(isSelected: selected, label: label, isStop: isStop, select: select))
    }
}
