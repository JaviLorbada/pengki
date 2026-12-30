import SwiftUI

/// What comes after a name in `RowWordsView`. Each brings the space before it,
/// so one that goes leaves none.
extension View {
    /// Why the row is flagged, or why a thing stays: always whole.
    func rowReason() -> some View {
        padding(.leading, 8).layoutPriority(1)
    }

    /// What gives way to the name and the reason, such as a branch.
    func rowDetail() -> some View {
        RoomLeft { padding(.leading, 8) }
    }
}
