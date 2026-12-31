import SwiftUI

/// Asks before a clean: how much goes and where, a line for each cost with
/// what goes and its size, and what needs care.
struct CleanQuestionSheetView: View {
    @Environment(CleaningModel.self) private var cleaning
    @Environment(\.dismiss) private var dismiss
    let pending: PendingClean
    let question: CleanQuestion

    static let width: CGFloat = 420

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(self.question.title)
                    .font(.title3.weight(.semibold))
                Text(self.question.destination)
                    .foregroundStyle(.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(self.question.lines, id: \.kind) { line in
                    CleanQuestionLineView(line: line)
                }
                ForEach(self.question.cautions, id: \.self) { caution in
                    CleanCautionView(text: caution)
                }
                if self.question.takesForGood {
                    DevelopmentNoteView()
                }
            }
            .padding(.top, 20)
            QuestionButtonsView(action: self.question.action, close: { self.dismiss() }, confirm: self.confirm)
                .padding(.top, 24)
        }
        .padding(20)
        .frame(width: Self.width)
    }

    private func confirm() {
        Task {
            await self.cleaning.confirmClean(self.pending)
        }
    }
}
