import AppKit
import Testing
@testable import PengkiApp

/// The live observer, on the workspace's message posted in this process
/// alone: no Space really changes.
@MainActor
@Suite("The active Space")
struct WorkspaceActiveSpaceTests {
    @Test
    func `the workspace's Space change message calls the handler`() async {
        let spaces = WorkspaceActiveSpace()
        let handler = SpaceHandler()
        spaces.onChange = handler.call
        let workspace = NSWorkspace.shared
        workspace.notificationCenter.post(NSWorkspace.ActiveSpaceDidChangeMessage(), subject: workspace)
        await Condition { handler.wasCalled }.met()
    }
}

/// What the observer calls.
@MainActor
@Observable
private final class SpaceHandler {
    private(set) var wasCalled = false

    func call() {
        self.wasCalled = true
    }
}
