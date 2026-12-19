import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Worktree words")
struct WorktreeCopyTests {
    @Test
    func `a row says why its worktree stays, or else its repository and branch`() {
        #expect(GitWorktree(named: "env", ignoredFiles: [".env"]).caption == "Holds .env, which git ignores")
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

    @Test
    func `a worktree holding files git ignores says so and lists them`() {
        let env = GitWorktree(named: "env", ignoredFiles: [".env"])
        #expect(env.whatHappens == "It holds a file git ignores, which removing it would delete. Move it out of "
            + "the worktree or delete it, and it can go.")
        #expect(env.ignoredFilesList == ".env")
        let two = GitWorktree(named: "two", ignoredFiles: [".env", ".idea/"])
        #expect(two.whatHappens.hasPrefix("It holds 2 files git ignores"))
        #expect(two.ignoredFilesList == ".env\n.idea/")
        #expect(sampleWorktrees[2].ignoredFilesList == nil)
        // A scan saved before Pengki looked can't say.
        var unknown = sampleWorktrees[2]
        unknown.ignoredFiles = nil
        #expect(unknown.keptBecause == "Couldn't check it for changes")
        #expect(unknown.whatHappens == "Git couldn't say whether it has changes, so it stays.")
    }

    @Test
    func `under the list, the screen says when Remove runs, files git ignores included`() {
        #expect(sampleWorktrees.removalRule == "Remove keeps the branch and runs only when there's nothing to lose: "
            + "no changes waiting to be committed, no files git ignores other than build output and dependencies, "
            + "and every commit on a branch.")
    }
}
