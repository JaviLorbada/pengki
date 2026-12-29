import SwiftUI

/// One cost in the question before a clean: its sign, what goes and its
/// size, and under them what comes after. VoiceOver reads it as one.
struct CleanQuestionLineView: View {
    let line: CleanQuestionLine

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CleanSignView(symbol: self.line.kind.symbol, isCaution: self.line.kind.isCaution)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(self.line.names)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let size = self.line.size {
                        Text(size)
                            .font(.callout.weight(.semibold))
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
                Text(self.line.kind.after)
                    .font(.callout)
                    .foregroundStyle(.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
