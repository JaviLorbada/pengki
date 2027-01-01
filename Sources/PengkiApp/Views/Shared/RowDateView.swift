import SwiftUI

/// A row's column for how long ago its thing was last used, wide enough for
/// "opened 22 minutes ago".
struct RowDateView: View {
    let text: String

    var body: some View {
        Text(self.text)
            .font(.callout)
            .foregroundStyle(.muted)
            .lineLimit(1)
            .frame(width: 136, alignment: .leading)
    }
}
