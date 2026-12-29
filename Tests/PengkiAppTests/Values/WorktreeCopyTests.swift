import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Worktree words")
struct WorktreeCopyTests {
    @Test
    func `a worktree goes by its branch, or its folder without one`() {
        let worktree = GitWorktree(
            path: "/Users/someone/tool/t3-30d62014",
            repository: "/Users/someone/Atlas",
            branch: "fix-login",
            kilobytes: 1,
            lastCommit: nil,
            changes: 0,
            ignoredFiles: [],
            commitsKept: true,
            isLocked: false,
        )
        #expect(worktree.title == "fix-login" && worktree.caption == "Atlas")
        #expect(GitWorktree(named: "code-7HNyPm", detached: true).title == "code-7HNyPm")
    }

    @Test(arguments: [
        (GitWorktree(named: "a"), nil),
        (GitWorktree(named: "a", changes: 1), "1 change not committed"),
        (GitWorktree(named: "a", changes: 4, ignoredFiles: [".env"]), "4 changes not committed"),
        (GitWorktree(named: "a", ignoredFiles: [".env"]), ".env, ignored by git"),
        (GitWorktree(named: "a", ignoredFiles: [".env", "b", "c"]), ".env and 2 more, ignored by git"),
        (GitWorktree(named: "a", commitsKept: false), "commits on no branch"),
        (GitWorktree(named: "a", locked: true, archive: "b"), "locked"),
        (GitWorktree(named: "a", archive: "build/A.xcarchive"), "an Xcode archive, build/A.xcarchive"),
        (GitWorktree(named: "a", innerRepository: "build/kit"), "a git repository, build/kit"),
        (GitWorktree(named: "a", sawAll: false), "couldn't look all through it"),
        (GitWorktree(named: "a", sawAll: nil), "couldn't look all through it"),
    ])
    func `a row says what its worktree would lose, the first of it`(worktree: GitWorktree, loss: String?) {
        #expect(worktree.loss == loss)
        #expect((worktree.loss == nil) == (worktree.wouldLose == nil))
        #expect(worktree.whatHappens.hasPrefix(loss == nil ? "Git removes the folder" : "It moves to the Trash"))
    }

    @Test
    func `a worktree with another disk in it, or that may have one, says so and shows no command`() {
        let disk = GitWorktree(named: "disk", locked: true, mountedDisks: ["build/mnt"])
        #expect(disk.loss == "another disk, mounted at build/mnt" && disk.lossHeading == "In the way")
        #expect(disk.whatHappens == "Another disk is mounted in it, at build/mnt, and removing it would delete that "
            + "disk's files too. Eject the disk, and it can go.")
        let unknown = GitWorktree(named: "unknown", mountedDisks: nil)
        #expect(unknown.loss == "couldn't check whether another disk is mounted in it")
        #expect(unknown.whatHappens == "Pengki couldn't check whether another disk is mounted in it. "
            + "It looks again before removing it.")
        #expect([disk, unknown, sampleWorktrees[0], sampleWorktrees[2]].map(\.showsCommand)
            == [false, false, false, true])
        #expect(sampleWorktrees[0].lossHeading == "Only here")
    }

    @Test
    func `the inspector says where the commits stay, and lists the files git ignores`() {
        #expect(sampleWorktrees[2].whatHappens.hasSuffix("The branch stays in portfolio, with all its commits."))
        #expect(sampleWorktrees[1].whatHappens.hasSuffix("A branch already holds its commits."))
        #expect(GitWorktree(named: "a", ignoredFiles: [".env", ".idea/"]).ignoredFilesList == ".env\n.idea/")
        #expect(sampleWorktrees[2].ignoredFilesList == nil)
        // A scan saved before Pengki looked can't say.
        var unknown = sampleWorktrees[2]
        unknown.ignoredFiles = nil
        #expect(unknown.loss == "couldn't check it for changes")
    }

    @Test
    func `a worktree without a commit for as long as the setting says is flagged, in the other screens' words`() {
        let committed = sampleWorktrees[2].lastCommit ?? .distantPast
        let later = { (days: Double) in committed.addingTimeInterval(days * 24 * 3600) }
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(45)) == "45 days unchanged")
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(30)) == "30 days unchanged")
        #expect(sampleWorktrees[2].badge(staleDays: 30, now: later(29.9)) == nil, "a recent one keeps plain words")
        #expect(sampleWorktrees[2].badge(staleDays: 60, now: later(45)) == nil)
        // One with something else to lose is flagged all the same: it's locked.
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
    func `VoiceOver hears a row's name, size, last commit and what it would lose`() {
        let later = (sampleWorktrees[0].lastCommit ?? .distantPast).addingTimeInterval(45 * 24 * 3600)
        let size = SizeText.of(kilobytes: 623_000)
        #expect(sampleWorktrees[2].accessibilityLabel(now: later)
            == "marble-game-exploration-2c9287, \(size), \(WorktreeCommit(sampleWorktrees[2], now: later).text)")
        #expect(sampleWorktrees[4].accessibilityLabel(now: later).hasSuffix(" days ago, locked"))
    }
}
