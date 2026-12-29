import PengkiKit
import SwiftUI

/// Under the line of the part opened from the biggest things: where it was
/// opened from, and that it isn't ticked while others are, since the button
/// under the inspector cleans those and not it.
struct OpenedNoteView: View {
    @Environment(MarksModel.self) private var marks
    let pointedOut: PointedOut
    let item: Item

    var body: some View {
        let isLeft = self.marks.leaves(self.pointedOut.line, of: self.item)
        Text(self.pointedOut.note + (isLeft ? ", not ticked" : ""))
            .font(.caption)
            .foregroundStyle(.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
