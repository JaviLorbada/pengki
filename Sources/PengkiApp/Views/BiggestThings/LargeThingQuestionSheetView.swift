import SwiftUI

/// Asks before one big thing goes to the Trash, from where it can be put back.
struct LargeThingQuestionSheetView: View {
    @Environment(\.dismiss) private var dismiss
    let question: LargeThingQuestion
    let confirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(self.question.title)
                    .font(.title3.weight(.semibold))
                Text(self.question.detail)
                    .foregroundStyle(.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            if !self.question.cautions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(self.question.cautions, id: \.self) { caution in
                        CleanCautionView(text: caution)
                    }
                }
                .padding(.top, 20)
            }
            QuestionButtonsView(action: self.question.action, close: { self.dismiss() }, confirm: self.confirm)
                .padding(.top, 24)
        }
        .padding(20)
        .frame(width: CleanQuestionSheetView.width)
    }
}
