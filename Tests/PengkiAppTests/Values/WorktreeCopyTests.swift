import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Worktree words")
struct WorktreeCopyTests {
    @Test
    func `a row says why its worktree stays, or else its repository and branch`() {
        #expect(sampleWorktrees[0].caption == "15 changes not committed")
        #expect(sampleWorktrees[1].caption == "portfolio, detached")
    }

    @Test
    func `each worktree says what removing it does, or why it stays`() {
        func words(_ index: Int) -> String { sampleWorktrees[index].whatHappens }
        #expect(words(0).hasPrefix("It has 15 changes not committed. Commit or discard them"))
        var one = sampleWorktrees[0]
        one.changes = 1
        #expect(one.whatHappens.hasPrefix("It has a change not committed. Commit or discard it"))
        #expect(words(1).contains("A branch already holds its commits, so nothing committed is lost."))
        #expect(words(2).contains("The branch javi/feature-with-a-long-branch-name stays in the repository"))
        #expect(words(3).hasPrefix("It has commits on no branch"))
        #expect(words(4).hasPrefix("It's locked"))
    }
}
