import SwiftUI

/// Asks before deleting every shut-down simulator Xcode made for previews
/// and tests, and names the booted ones it leaves.
struct DeleteSimulatorsSheetView: View {
    @Environment(SimulatorsViewModel.self) private var simulatorsViewModel
    @Environment(\.dismiss) private var dismiss
    let deletion: SimulatorsDeletion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(self.deletion.question)
                .font(.title3.weight(.semibold))
            Text(self.deletion.size)
                .foregroundStyle(.muted)
            Text(self.deletion.warning)
                .fixedSize(horizontal: false, vertical: true)
            if let skipped = self.deletion.skippedNote {
                Text(skipped)
                    .fixedSize(horizontal: false, vertical: true)
            }
            DevelopmentNoteView()
            if let blocked = self.simulatorsViewModel.pendingDeletionBlock {
                Text(blocked).foregroundStyle(StatusColor.flagged.words)
            } else if let error = self.simulatorsViewModel.deletion.error {
                Text(error).foregroundStyle(StatusColor.flagged.words)
            }
            QuestionButtonsView(
                action: self.deletion.action,
                progress: self.simulatorsViewModel.isConfirmingRemoval ? "Deleting…" : nil,
                canCancel: !self.simulatorsViewModel.isConfirmingRemoval,
                canConfirm: self.simulatorsViewModel.canConfirmDeletion,
                close: { self.dismiss() },
                confirm: {
                    Task {
                        await self.simulatorsViewModel.confirm(self.deletion)
                    }
                },
            )
            .padding(.top, 10)
        }
        .padding(20)
        .frame(width: 460)
        .interactiveDismissDisabled(self.simulatorsViewModel.isConfirmingRemoval)
    }
}
