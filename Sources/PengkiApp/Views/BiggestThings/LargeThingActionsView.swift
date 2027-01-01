import SwiftUI

/// At the foot of the inspector for a big thing no other screen lists: Move to
/// Trash, or Put Back once it is there. Nothing for one that has to stay:
/// "What happens" says why.
struct LargeThingActionsView: View {
    @Environment(BiggestThingsViewModel.self) private var model
    let found: FoundThing

    var body: some View {
        let removal = self.model.removal
        VStack(spacing: 10) {
            if let busy = removal.busy, busy.id == self.found.id {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text(busy.text).font(.callout).foregroundStyle(.muted)
                }
                .accessibilityElement(children: .combine)
            }
            self.button(removal)
                .controlSize(.large)
                .disabled(removal.block != nil)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .task(id: self.found) {
            await removal.inspect(self.found)
        }
    }

    @ViewBuilder
    private func button(_ removal: BigThingRemoval) -> some View {
        if self.found.isInTrash {
            Button("Put Back") {
                Task {
                    await removal.putBack(self.found)
                }
            }
            .buttonStyle(.glass)
            .help(Text(removal.block ?? "Move it from the Trash back where it was"))
        } else if removal.verdict(on: self.found) == .canGo {
            Button("Move to Trash") {
                Task {
                    await removal.ask(about: self.found)
                }
            }
            .buttonStyle(.prominentAction)
            .help(Text(removal.block ?? "Asks first, and says what goes."))
        }
    }
}
