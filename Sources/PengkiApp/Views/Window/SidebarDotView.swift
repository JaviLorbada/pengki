import SwiftUI

/// A cache's dot in the sidebar: white on the selection's color, or a blue one
/// would vanish on it. A view of its own, since the list tells only what is
/// inside a row that the row is selected.
struct SidebarDotView: View {
    @Environment(\.backgroundProminence) private var backgroundProminence
    let color: Color

    var body: some View {
        DotView(color: self.backgroundProminence == .increased ? .white : self.color)
    }
}
