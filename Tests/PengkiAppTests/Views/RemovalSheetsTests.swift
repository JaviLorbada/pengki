import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The sheets that ask before removing something for good.
@MainActor
@Suite("Removal sheets")
struct RemovalSheetsTests {
    @Test(arguments: [["build/mnt"], nil])
    func `one for a worktree with another disk in it has only OK`(disks: [String]?) async {
        let app = await FakeApp().scannedApp()
        let texts = { (loss: WorktreeLoss) in
            let question = WorktreeQuestion(worktree: sampleWorktrees[2], loss: loss)
            let sheet = RemoveWorktreeSheetView(question: question).environment(models: app)
            return AccessibilityTree(sheet, width: 460, height: 500).all.map { "\($0.label)\($0.value)" }
        }
        let free = texts(WorktreeLoss(changedFiles: ["README"]))
        #expect(free.contains("Move to Trash") && free.contains("Cancel"))
        let held = texts(WorktreeLoss(changedFiles: ["README"], mountedDisks: disks))
        #expect(held.contains("OK") && !held.contains("Move to Trash") && !held.contains("Cancel"))
    }

    @Test(arguments: [true, false])
    func `each says it when a development build asks in the account's own home, and only then`(
        isAccountHome: Bool,
    ) async throws {
        let app = await FakeApp().scannedApp(isAccountHome: isAccountHome)
        let simulators = sampleSimulators.filter { $0.deviceSet != .default }
        let homebrew = PendingClean(items: [.homebrew], stage: .confirm)
        let sheets = try [
            AnyView(CleanQuestionSheetView(
                pending: homebrew,
                question: CleanQuestion(homebrew, moveToTrash: true),
            )),
            AnyView(RemoveRuntimeSheetView(runtime: sampleExtras.runtimes[1])),
            AnyView(RemoveWorktreeSheetView(question: WorktreeQuestion(
                worktree: sampleWorktrees[0],
                loss: WorktreeLoss(changedFiles: ["README"]),
            ))),
            AnyView(SimulatorActionSheetView(request: SimulatorRequest(
                action: .delete,
                simulator: #require(simulators.first),
            ))),
            AnyView(DeleteSimulatorsSheetView(deletion: SimulatorsDeletion(simulators))),
        ]
        for (index, sheet) in sheets.enumerated() {
            let tree = AccessibilityTree(sheet.environment(models: app), width: 460, height: 500)
            let texts = tree.all.map { "\($0.label)\($0.value)" }
            #expect(texts.contains { $0.contains("Cancel") }, "sheet \(index) is drawn")
            #expect(texts.contains("This is a development build, in your own home folder.") == isAccountHome)
        }
    }
}
