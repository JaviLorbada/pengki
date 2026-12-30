import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Removing a worktree that holds work, with the real models, the kit and git
/// on a fake home.
@MainActor
@Suite("Removing a worktree, end to end")
struct WorktreeRemovalFlowTests {
    private let fake = FakeApp()

    @Test
    func `it goes to the Trash once confirmed, and Put Back returns it as it was`() async throws {
        let app = try await self.fake.appWithAWorktree()
        let worktree = try #require(app.worktrees.worktrees.first)
        #expect(worktree.wouldLose == "1 change not committed")
        await app.worktrees.askToRemove(worktree)
        let question = try #require(app.worktrees.alert)
        #expect(question.lines.map(\.detail) == ["notes.txt"])
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))

        await app.worktrees.confirm(question)
        #expect(app.worktrees.worktrees.isEmpty)
        #expect(FileManager.default.fileExists(atPath: "\(self.fake.home.root)/Trash/fix-login/notes.txt"))

        await app.worktrees.putBack()
        #expect(app.worktrees.problem == nil)
        #expect(app.worktrees.worktrees == [worktree])
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))
    }

    @Test
    func `Put Back waits for a clean, and says that rather than that it failed`() async throws {
        let app = try await self.fake.appWithAWorktree()
        let worktree = try #require(app.worktrees.worktrees.first)
        await app.worktrees.askToRemove(worktree)
        try await app.worktrees.confirm(#require(app.worktrees.alert))

        _ = try #require(app.scan.beginCleaning())
        #expect(app.worktrees.removalBlock == "Wait for the clean or Put Back to finish.")
        await app.worktrees.putBack()
        #expect(app.worktrees.problem == "Wait for the clean or Put Back to finish.")
        #expect(app.worktrees.trashed.map(\.worktree) == [worktree])

        app.scan.endCleaning(warnings: [])
        #expect(app.worktrees.removalBlock == nil)
        await app.worktrees.putBack()
        #expect(app.worktrees.problem == nil)
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))
    }

    @Test
    func `marking everything never takes a worktree`() async throws {
        let app = try await self.fake.appWithAWorktree()
        app.marks.markAll(in: nil)
        await app.overview.clean(app.marks.markedRows(in: nil).map(\.item))
        #expect(FileManager.default.fileExists(atPath: self.fake.worktreeNotes))
        #expect(app.worktrees.worktrees.count == 1)
    }
}
