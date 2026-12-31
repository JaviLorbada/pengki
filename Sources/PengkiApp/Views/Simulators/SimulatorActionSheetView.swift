import SwiftUI

/// Asks before deleting or erasing one simulator.
struct SimulatorActionSheetView: View {
    @Environment(SimulatorsViewModel.self) private var simulatorsViewModel
    @Environment(\.dismiss) private var dismiss
    let request: SimulatorRequest

    var body: some View {
        let action = self.request.action
        VStack(alignment: .leading, spacing: 14) {
            Text(action.question(self.request.simulator))
                .font(.title3.weight(.semibold))
            Text(self.request.simulator.detail)
                .foregroundStyle(.muted)
            Text(action.warning)
                .fixedSize(horizontal: false, vertical: true)
            DevelopmentNoteView()
            if let blocked = self.simulatorsViewModel.pendingRemovalBlock {
                Text(blocked).foregroundStyle(StatusColor.flagged.words)
            } else if let error = self.simulatorsViewModel.removal.error {
                Text(error).foregroundStyle(StatusColor.flagged.words)
            }
            QuestionButtonsView(
                action: action.confirmation,
                progress: self.simulatorsViewModel.isConfirmingRemoval ? action.progress : nil,
                canCancel: !self.simulatorsViewModel.isConfirmingRemoval,
                canConfirm: self.simulatorsViewModel.canConfirmRemoval,
                close: { self.dismiss() },
                confirm: {
                    Task {
                        await self.simulatorsViewModel.confirm(self.request)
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
