import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A worktree on its way to the Trash and back, with git on a fake home.
@MainActor
@Suite("Removing a worktree from the list")
struct ScanModelWorktreeTests {
    private let fake = FakeApp()

    @Test
    func `it leaves the list with the folder, and Put Back returns both`() async throws {
        let scan = try await self.fake.scanModelWithAWorktree()
        let worktree = try #require(scan.extras?.worktrees.first)
        let loss = try #require(await scan.loss(of: worktree))
        #expect(loss == WorktreeLoss(changedFiles: ["notes.txt"]))

        // Not told of the file, so nothing goes.
        #expect(await scan.removeWorktree(worktree, accepting: WorktreeLoss()) == .holdsMore(loss))
        #expect(scan.extras?.worktrees == [worktree])
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))

        guard case let .trashed(trashed) = await scan.removeWorktree(worktree, accepting: loss) else {
            Issue.record("not moved to the Trash")
            return
        }

        #expect(scan.extras?.worktrees == [])
        #expect(!FileManager.default.fileExists(atPath: self.fake.worktreeNotes))
        #expect(!scan.isRemovingListing && !scan.isLoadingWorktrees)

        #expect(await scan.putBack([trashed]) == [.back])
        #expect(scan.extras?.worktrees == [worktree])
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))
    }

    @Test
    func `one whose branch git refuses is listed again too`() async throws {
        let scan = try await self.fake.scanModelWithAWorktree()
        let worktree = try #require(scan.extras?.worktrees.first)
        let loss = WorktreeLoss(changedFiles: ["notes.txt"])
        guard case let .trashed(trashed) = await scan.removeWorktree(worktree, accepting: loss) else {
            Issue.record("not moved to the Trash")
            return
        }

        // The repository takes the branch meanwhile.
        let runner = LiveProcessRunner(environment: self.fake.environment())
        let output = await runner.run("git", ["-C", worktree.repository, "switch", "-q", "fix-login"])
        try #require(output?.succeeded == true)
        #expect(await scan.putBack([trashed]) == [.incomplete])
        #expect(scan.extras?.worktrees.map(\.path) == [worktree.path])
    }

    @Test
    func `a removal waits for a scan, and one waits for another`() async throws {
        let scan = try await self.fake.scanModelWithAWorktree()
        let worktree = try #require(scan.extras?.worktrees.first)
        let loss = WorktreeLoss(changedFiles: ["notes.txt"])
        async let first = scan.removeWorktree(worktree, accepting: loss)
        async let second = scan.removeWorktree(worktree, accepting: loss)
        #expect(await [first, second].count { $0 == .failed } == 1)

        scan.scan()
        #expect(scan.removalBlock == "Wait for the scan to finish.")
        #expect(await scan.removeWorktree(worktree, accepting: loss) == .failed)
        scan.stopScan()
        await Condition { !scan.isScanTaskRunning }.met()
    }
}
