import Foundation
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
    func `a worktree with another disk in it, or that may have one, says so and shows no command`() {
        let disk = GitWorktree(named: "disk", mountedDisks: ["build/mnt"])
        #expect(disk.whatHappens == "Another disk is mounted in it, at build/mnt, and removing it would delete that "
            + "disk's files too. Eject the disk, and it can go.")
        let unknown = GitWorktree(named: "unknown", mountedDisks: nil)
        #expect(unknown.whatHappens == "Pengki couldn't check whether another disk is mounted in it, so it stays. "
            + "Scan again to check.")
        #expect([disk, unknown, sampleWorktrees[2]].map(\.showsCommand) == [false, false, true])
        #expect(disk.removalTitle == "Eject the disk in disk first" && disk.removalText == disk.whatHappens)
        #expect(unknown.removalTitle == "unknown can't go right now")
        #expect(unknown.removalText == "Pengki couldn't check whether another disk is mounted in it, and removing it "
            + "would delete that disk's files too. Try again in a moment.")
        #expect(GitWorktree(named: "two", mountedDisks: ["a", "b"]).removalText == "Other disks are mounted in it, at "
            + "a and b, and removing it would delete their files too. Eject them, and it can go.")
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
    func `a worktree without a commit for as long as the setting says is flagged, in the other screens' words`() {
        let committed = sampleWorktrees[2].lastCommit ?? .distantPast
        let later = { (days: Double) in committed.addingTimeInterval(days * 24 * 3600) }
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(45)) == "45 days unchanged")
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(30)) == "30 days unchanged")
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(29.9)) == nil, "a recent one keeps plain words")
        #expect(sampleWorktrees[2].badge(staleDays: 60, now: later(45)) == nil)
        // One kept for another reason is flagged all the same: it's locked.
        #expect(sampleWorktrees[4].badge(staleDays: 30, now: later(45)) == "45 days unchanged")
        var none = sampleWorktrees[2]
        none.lastCommit = nil
        #expect(none.badge(staleDays: 30, now: later(45)) == nil)
    }

    @Test
    func `one whose last commit git couldn't tell isn't said to have none`() {
        var worktree = sampleWorktrees[2]
        #expect(worktree.lastCommitText.hasPrefix("committed 20"))
        worktree.lastCommit = nil
        #expect(worktree.lastCommitText == "last commit unknown")
    }

    @Test
    func `changes not committed may be newer than the last commit, so they keep a worktree from being flagged`() {
        let later = (sampleWorktrees[0].lastCommit ?? .distantPast).addingTimeInterval(45 * 24 * 3600)
        #expect(sampleWorktrees[0].badge(staleDays: 30, now: later) == nil)
        var unknown = sampleWorktrees[2]
        unknown.changes = nil
        #expect(unknown.badge(staleDays: 30, now: later) == nil)
    }

    @Test
    func `VoiceOver hears a row's name, size, flag and why it stays`() {
        let later = (sampleWorktrees[0].lastCommit ?? .distantPast).addingTimeInterval(45 * 24 * 3600)
        let size = SizeText.of(kilobytes: 623_000)
        #expect(sampleWorktrees[2].accessibilityLabel(staleDays: 30, now: later)
            == "marble-game-exploration-2c9287, \(size), 45 days unchanged")
        #expect(sampleWorktrees[4].accessibilityLabel(staleDays: 30, now: later)
            == "sync-integration-review-workflow-264975, \(size), 45 days unchanged, Locked")
        #expect(sampleWorktrees[0].accessibilityLabel(staleDays: 30, now: later)
            == "portfolio-copy-typography-ec440f, \(size), 15 changes not committed")
    }
}
