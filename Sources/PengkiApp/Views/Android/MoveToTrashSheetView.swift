import SwiftUI

/// Asks before an emulator, or a folder in `~/.gradle`, goes to the Trash, laid
/// out as the question before a clean.
struct MoveToTrashSheetView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(\.dismiss) private var dismiss
    let question: TrashQuestion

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
                CleanQuestionLineView(line: self.question.line)
                ForEach(self.question.cautions, id: \.self) { caution in
                    CleanCautionView(text: caution)
                }
            }
            .padding(.top, 20)
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", role: .cancel) {
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Move to Trash") {
                    Task {
                        await self.android.remove(self.question)
                    }
                }
                .buttonStyle(.prominentAction)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .buttonBorderShape(.capsule)
            .disabled(self.android.removal.isRemoving)
            .padding(.top, 24)
        }
        .padding(20)
        .frame(width: CleanQuestionSheetView.width)
        .interactiveDismissDisabled(self.android.removal.isRemoving)
    }
}
