import SwiftUI

/// The sheets that ask before removing what a scan listed: a runtime, a
/// simulator, the previews and tests simulators, a worktree, an emulator,
/// or a folder of Gradle's.
struct RemovalSheetsModifier: ViewModifier {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(SimulatorsViewModel.self) private var simulators
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(AndroidViewModel.self) private var android
    @Environment(ScanModel.self) private var scan

    func body(content: Content) -> some View {
        @Bindable var runtimeRemoval = self.runtimes.removal
        @Bindable var simulatorRemoval = self.simulators.removal
        @Bindable var simulatorsDeletion = self.simulators.deletion
        @Bindable var worktreeRemoval = self.worktrees.removal
        @Bindable var androidRemoval = self.android.removal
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
            .sheet(item: $androidRemoval.pending) { question in
                MoveToTrashSheetView(question: question)
                    .environment(self.android)
            }
            .modifier(WorktreeAlertModifier())
    }
}
