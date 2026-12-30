import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The sheets that ask before removing what a scan listed.
@MainActor
@Suite("Removal sheets")
struct RemovalSheetsTests {
    @Test(arguments: [["build/mnt"], nil])
    func `one for a worktree with another disk in it has only OK, and no command`(disks: [String]?) async {
        let app = await FakeApp().scannedApp()
        let texts = { (worktree: GitWorktree) in
            let sheet = RemoveWorktreeSheetView(worktree: worktree).environment(models: app)
            return AccessibilityTree(sheet, width: 460, height: 500).all.map { "\($0.label)\($0.value)" }
        }
        let free = sampleWorktrees[2]
        #expect(texts(free).contains { $0.contains("worktree remove") })
        let held = texts(free.replacing(mountedDisks: disks))
        #expect(held.contains("OK"))
        #expect(!held.contains { $0.contains("worktree remove") || $0.contains("Remove Worktree") || $0 == "Cancel" })
    }

    @Test(arguments: [true, false])
    func `each says it when a development build asks in the account's own home, and only then`(
        isAccountHome: Bool,
    ) async throws {
        let app = await FakeApp().scannedApp(isAccountHome: isAccountHome)
        let simulators = sampleSimulators.filter { $0.deviceSet != .default }
        let sheets = try [
            AnyView(RemoveRuntimeSheetView(runtime: sampleExtras.runtimes[1])),
            AnyView(RemoveWorktreeSheetView(worktree: sampleWorktrees[0])),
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

    @Test
    func `a running simulator's sheet says it is shut down first`() throws {
        let app = FakeApp().app(extras: sampleExtras)
        let running = sampleSimulators[0]
        app.simulators.ask(.delete, about: running)
        let sheet = try SimulatorActionSheetView(request: #require(app.simulators.removal.pending))
        let tree = AccessibilityTree(sheet.environment(models: app), width: 460, height: 500)
        #expect(tree.all.contains { running.runningNote == "\($0.label)\($0.value)" })
    }
}
