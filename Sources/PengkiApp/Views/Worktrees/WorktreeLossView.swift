import SwiftUI

/// What only the worktree has: each thing after a caution sign, its names under it.
struct WorktreeLossView: View {
    let lines: [WorktreeLossLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(self.lines) { line in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.black, StatusColor.caution.color)
                        .frame(width: 20, height: 16)
                        // The question's title says it to VoiceOver.
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(line.title)
                            .fontWeight(.medium)
                        Text(line.detail)
                            .font(.callout)
                            .foregroundStyle(.muted)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
