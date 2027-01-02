import SwiftUI

/// The sheets that ask before removing what a scan listed: a runtime, a
/// simulator, the previews and tests simulators, a worktree, or a big thing that
/// no other screen has.
struct RemovalSheetsModifier: ViewModifier {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(SimulatorsViewModel.self) private var simulators
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(BiggestThingsViewModel.self) private var biggestThings
    @Environment(ScanModel.self) private var scan

    func body(content: Content) -> some View {
        @Bindable var runtimeRemoval = self.runtimes.removal
        @Bindable var simulatorRemoval = self.simulators.removal
        @Bindable var simulatorsDeletion = self.simulators.deletion
        @Bindable var worktreeRemoval = self.worktrees.removal
        content
            .sheet(item: $runtimeRemoval.pending) { runtime in
                RemoveRuntimeSheetView(runtime: runtime)
                    .environment(self.runtimes)
                    .environment(self.scan)
            }
            .sheet(item: $simulatorRemoval.pending) { request in
                SimulatorActionSheetView(request: request)
                    .environment(self.simulators)
                    .environment(self.scan)
            }
            .sheet(item: $simulatorsDeletion.pending) { deletion in
                DeleteSimulatorsSheetView(deletion: deletion)
                    .environment(self.simulators)
                    .environment(self.scan)
            }
            .sheet(item: $worktreeRemoval.pending) { question in
                RemoveWorktreeSheetView(question: question)
                    .environment(self.worktrees)
                    .environment(self.scan)
            }
            .sheet(item: Binding(
                get: { self.biggestThings.removal.asked },
                set: {
                    if $0 == nil {
                        self.biggestThings.removal.dismiss()
                    }
                },
            )) { asked in
                LargeThingQuestionSheetView(question: asked.question) {
                    Task {
                        await self.biggestThings.removal.confirm(asked)
                    }
                }
            }
            .modifier(WorktreeAlertModifier())
    }
}
