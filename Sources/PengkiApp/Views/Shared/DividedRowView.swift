import SwiftUI

/// A list's row with the divider over it, as one view. Scrolling to a row goes
/// to the first view its `ForEach` made for it: with the divider apart, to the
/// divider, which leaves the row itself out of sight.
struct DividedRowView<Row: View>: View {
    @ViewBuilder let row: Row

    var body: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.6)
            self.row
        }
    }
}
