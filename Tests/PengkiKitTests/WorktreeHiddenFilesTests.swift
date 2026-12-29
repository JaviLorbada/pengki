import Testing
@testable import PengkiKit

@Suite("Git worktrees, with untracked files hidden")
struct WorktreeHiddenFilesTests {
    @Test
    func `git settings that hide untracked files don't hide what a worktree would lose`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.git(["config", "--global", "status.showUntrackedFiles", "no"])
        let clean = fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        let changed = fixture.add(home.path(".tool/worktrees/changed"), branch: "changed")
        home.write("\(changed)/notes.txt", "draft\n")
        let engine = try mac.engine()

        let worktrees = await engine.extras().worktrees
        let cleanOne = try #require(worktrees.first { $0.name == "clean" })
        let changedOne = try #require(worktrees.first { $0.name == "changed" })
        #expect(cleanOne.keptBecause == nil)
        #expect(changedOne.keptBecause == "1 change not committed")
        #expect(await engine.removeWorktree(cleanOne) == .removed)
        #expect(!home.exists(clean))
        #expect(await engine.removeWorktree(changedOne) != .removed)
        // Nor does git remove it, for a file written since Pengki's own check.
        let git = LiveGitClient(runner: LiveProcessRunner(environment: home.environment))
        #expect(await !git.removeWorktree(changedOne.path, from: changedOne.repository))
        #expect(home.exists("\(changed)/notes.txt"))
    }
}
