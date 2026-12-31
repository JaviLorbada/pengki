import SwiftUI

/// A row's name and what the row says of it, on one line while the name and
/// the reason fit there whole. Otherwise the name takes all the width, on as
/// many lines as it needs, and the rest goes on a line of its own under it.
struct RowWordsView<Notes: View>: View {
    let name: String
    /// Each a `rowReason`, a `rowDetail` or a `RowDetailView`.
    @ViewBuilder let notes: Notes

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(self.name).fontWeight(.medium).fixedSize()
                self.notes
            }
            VStack(alignment: .leading, spacing: 3) {
                WholeNameView(name: self.name)
                    .fontWeight(.medium)
                    // The row's too, past the lines under the name.
                    .alignmentGuide(.firstLine) { $0[.firstLine] }
                Group(subviews: self.notes) { notes in
                    if !notes.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 0) { notes }
                            // The first note's space before it.
                            .padding(.leading, -8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
