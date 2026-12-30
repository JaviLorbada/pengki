import SwiftUI

/// What a row adds after a name and its flag, such as a worktree's branch: the
/// first to give way. With room for a few letters only, it goes whole, and
/// the space before it too.
struct RowDetailView: View {
    let text: String

    var body: some View {
        RoomLeft {
            ViewThatFits(in: .horizontal) {
                self.line
                self.line.frame(minWidth: 68, idealWidth: 68, maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: 0, height: 0)
            }
        }
    }

    private var line: some View {
        Text(self.text).font(.caption).foregroundStyle(.muted).lineLimit(1).padding(.leading, 8)
    }
}
