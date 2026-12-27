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
            HStack(spacing: 4) {
                Text(self.title).lineLimit(1)
                Spacer(minLength: 0)
                SidebarSizeView(kilobytes: self.kilobytes, showsZero: self.showsZero)
                    .opacity(self.isPrevious ? 0.5 : 1)
            }
        } icon: {
            // Clear still takes the mark's place.
            DotView(color: self.color ?? .clear)
        }
        .padding(.leading, self.color == nil ? -self.outlineIndent : 0)
    }
}
