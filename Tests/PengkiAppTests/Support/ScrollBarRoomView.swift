import SwiftUI
@testable import PengkiApp

/// The item's inspector with `room` for a scroll bar, and none for the Mac's
/// own: where those always show, they would take theirs, and wrap the lines,
/// before the test does.
struct ScrollBarRoomView: View {
    let room: ScrollBarRoom

    var body: some View {
        ItemInspectorView()
            .contentMargins(.trailing, self.room.width, for: .scrollContent)
            .scrollIndicators(.never)
    }
}
