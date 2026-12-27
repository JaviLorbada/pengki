import SwiftUI

/// A screen's list for the keyboard, as a table is: one Tab stop, focused by
/// a click too, where Up and Down move the selection, and the inspector
/// follows. They stop on the first and last rows, and repeat while held.
/// The selected row scrolls into view, and so does the one chosen before the
/// list shows. The selection's highlight shows the focus, so there is no ring.
/// A list shown on another screen for reference, where its rows are never
/// drawn selected, isn't a stop at all.
///
/// For VoiceOver the list is a group named `label`, the element focused,
/// and each row stays an element of its own inside it. VoiceOver moves to
/// the row the arrows select, so it reads it.
struct ListKeys<ID: Hashable>: ViewModifier {
    let label: String
    /// Whether the list takes the focus, as it does on its own screen.
    let isFocusable: Bool
    /// The row chosen before the list shows, to open with it in view. The
    /// Overview gives none, or its chart would scroll away.
    let chosen: ID?
    /// VoiceOver's place in the list: each row is bound to its id.
    let spoken: AccessibilityFocusState<ID?>.Binding
    /// Selects the row above or below, and gives its id.
    let move: @MainActor (RowMove) -> ID?
    /// What Space does to the selected row, if anything.
    let space: (@MainActor () -> Void)?

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .accessibilityElement(children: .contain)
                .accessibilityLabel(self.label)
                .focusable(self.isFocusable)
                .focusEffectDisabled()
                .onAppear {
                    if self.isFocusable, let chosen {
                        proxy.scrollTo(chosen)
                    }
                }
                // Key presses, not move commands, which the scroll view
                // around the list takes first. With a modifier, an arrow is
                // left to the system and the app.
                .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow]) { press in
                    guard press.modifiers.isDisjoint(with: [.shift, .control, .option, .command]) else {
                        return .ignored
                    }

                    switch press.key {
                    case .upArrow:
                        self.scroll(to: self.move(.up), proxy)
                    case .downArrow:
                        self.scroll(to: self.move(.down), proxy)
                    default:
                        // Left and Right do nothing in a list, without a beep.
                        break
                    }
                    return .handled
                }
                .onKeyPress(.space, phases: .down) { _ in
                    guard let space else {
                        return .ignored
                    }

                    space()
                    return .handled
                }
        }
    }

    private func scroll(to id: ID?, _ proxy: ScrollViewProxy) {
        guard let id else {
            return
        }

        proxy.scrollTo(id)
        self.spoken.wrappedValue = id
    }
}

extension View {
    func listKeys<ID: Hashable>(
        _ label: String,
        isFocusable: Bool = true,
        chosen: ID? = nil,
        spoken: AccessibilityFocusState<ID?>.Binding,
        move: @escaping @MainActor (RowMove) -> ID?,
        space: (@MainActor () -> Void)? = nil,
    ) -> some View {
        modifier(ListKeys(
            label: label,
            isFocusable: isFocusable,
            chosen: chosen,
            spoken: spoken,
            move: move,
            space: space,
        ))
    }
}
