import SwiftUI

/// A row of the sidebar with a size: what it is, and how much space it takes.
/// A `Label`, like Overview and the groups' own rows, so macOS puts every
/// mark in one column and every name in another, at each sidebar icon size.
struct SidebarRowView: View {
    let title: String
    let kilobytes: Int64?
    /// A cache's color. None for what is inside a group, whose name starts
    /// where the group's does.
    var color: Color?
    /// False leaves a size of zero out rather than saying "Zero KB".
    var showsZero = true
    /// The size is the last scan's.
    var isPrevious = false

    /// How far the list moves what is inside a group: 12 points, at each
    /// sidebar icon size.
    private let outlineIndent: CGFloat = 12

    var body: some View {
        Label {
            // The size on the name's first line, where macOS keeps the dot.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // Never cut: a name too long for a line takes two, which the
                // list doesn't let it unless told.
                Text(self.title)
                    .modifier(RoomWhenChosen(alignment: .leading))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Two lines get the room one has, whose row stays as tall.
                    .padding(.vertical, 4)
                SidebarSizeView(kilobytes: self.kilobytes, showsZero: self.showsZero)
                    .modifier(RoomWhenChosen(alignment: .trailing))
                    .fixedSize()
                    .opacity(self.isPrevious ? 0.5 : 1)
            }
        } icon: {
            // With no color, its room is kept, so every name starts alike.
            if let color = self.color {
                SidebarDotView(color: color)
            } else {
                DotView(color: .clear)
            }
        }
        .padding(.leading, self.color == nil ? -self.outlineIndent : 0)
    }
}
