import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What the inspector says only a worktree holds.
@MainActor
@Suite("A worktree's details")
struct WorktreeDetailsViewTests {
    /// The lines under "Only here".
    private func onlyHere(_ worktree: GitWorktree) throws -> [String] {
        let app = FakeApp().app(extras: Extras(worktrees: [worktree]))
        let details = WorktreeDetailsView(worktree: worktree).environment(models: app)
        let texts = AccessibilityTree(details, width: 300, height: 900)
            .all
            // Text that can be selected is in an element that says it too.
            .filter(\.children.isEmpty)
            .map { $0.label.isEmpty ? $0.value : $0.label }
            .filter { !$0.isEmpty }
        let start = try #require(texts.firstIndex(of: "Only here"))
        let end = try #require(texts.firstIndex(of: "What happens"))
        return Array(texts[(start + 1)..<end])
    }

    @Test(arguments: [[".env"], [".env", ".idea/"]])
    func `the files git ignores are said apart from the changes, in the question's words`(files: [String]) throws {
        let worktree = GitWorktree(named: "a", changes: 3, ignoredFiles: files)
        let question = WorktreeQuestion(
            worktree: worktree,
            loss: WorktreeLoss(changedFiles: ["b", "c", "d"], ignoredFiles: files),
        )
        let lines = try self.onlyHere(worktree)
        #expect(lines == ["3 changes not committed", question.lines[1].title, files.joined(separator: "\n")])
        #expect(lines[1] == (files.count == 1 ? "1 file git ignores" : "2 files git ignores"))
    }

    @Test
    func `with nothing else to lose, the files git ignores are said once`() throws {
        #expect(try self.onlyHere(GitWorktree(named: "a", ignoredFiles: [".env"])) == ["1 file git ignores", ".env"])
        #expect(try self.onlyHere(GitWorktree(named: "a", changes: 1)) == ["1 change not committed"])
        #expect(try self.onlyHere(GitWorktree(named: "a", ignoredFiles: [".env"], locked: true))
            == ["locked", "1 file git ignores", ".env"])
    }
}
