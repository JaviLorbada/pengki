import SwiftUI

/// Above the list: that Pengki still looks for what else is big, what to do to
/// see more, or that there is nothing more.
struct LargeThingsNoticeView: View {
    @Environment(BiggestThingsViewModel.self) private var model

    var body: some View {
        if let text = self.model.lookingText {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(text).foregroundStyle(.muted)
            }
            .font(.callout)
            .accessibilityElement(children: .combine)
        }
        ForEach(self.model.lookSummary?.notes ?? [], id: \.self) { note in
            Text(note)
                .font(.callout)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
