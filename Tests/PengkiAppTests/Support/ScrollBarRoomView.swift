import SwiftUI
@testable import PengkiApp

/// The item's inspector with `room` for a scroll bar.
struct ScrollBarRoomView: View {
    let room: ScrollBarRoom

    var body: some View {
        ItemInspectorView().contentMargins(.trailing, self.room.width, for: .scrollContent)
    }
}
