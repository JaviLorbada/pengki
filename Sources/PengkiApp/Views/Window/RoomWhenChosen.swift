import SwiftUI

/// Gives a sidebar row's words the room they take while the row is chosen,
/// when the list makes them bolder. Without it a name that just fits would
/// wrap, and its row grow, as it is chosen.
struct RoomWhenChosen: ViewModifier {
    let alignment: Alignment

    func body(content: Content) -> some View {
        content
            .bold()
            .hidden()
            .overlay(alignment: self.alignment) {
                content
            }
    }
}
