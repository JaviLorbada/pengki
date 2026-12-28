import PengkiKit
import SwiftUI

/// Under the line of the part opened from the biggest things: where it was
/// opened from, and that it isn't ticked while others are, since the button
/// under the inspector cleans those and not it.
struct OpenedNoteView: View {
    @Environment(MarksModel.self) private var marks
    let opened: OpenedPart
    let result: ItemResult

    var body: some View {
        let isLeft = self.opened.line(in: self.result).map { self.marks.leaves($0, of: self.opened.item) } ?? false
        Text(self.opened.note(in: self.result) + (isLeft ? ", not ticked" : ""))
            .font(.caption)
            .foregroundStyle(.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
