import SwiftUI

/// What needs care in the question before a clean, such as a git repository
/// that goes too, beside the caution sign.
struct CleanCautionView: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CleanSignView(symbol: "exclamationmark.triangle.fill", isCaution: true)
            Text(self.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
