import SwiftUI

/// Above a list, what was moved from it to the Trash, with Put Back, and what
/// went wrong last. Nothing when there is neither.
struct TrashNoticeView: View {
    /// "Moved Gradle's caches folder to the Trash, 9 GB."
    let trashed: String?
    let problem: String?
    /// Why nothing can be put back right now, or nil when it can.
    let block: LocalizedStringResource?
    let putBack: @MainActor () async -> Void

    var body: some View {
        if let trashed {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(trashed)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Put Back") {
                    Task {
                        await self.putBack()
                    }
                }
                .buttonStyle(.link)
                .disabled(self.block != nil)
                .help(Text(self.block ?? "Put Back"))
            }
            .font(.callout)
        }
        if let problem {
            Label(problem, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(StatusColor.flagged.words)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
