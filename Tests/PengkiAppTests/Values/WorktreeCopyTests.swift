import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Worktree words")
struct WorktreeCopyTests {
    @Test
    func `a row says what its worktree would lose, or else its repository and branch`() {
        #expect(GitWorktree(named: "env", ignoredFiles: [".env"]).caption == "Holds .env, which git ignores")
        #expect(sampleWorktrees[0].caption == "15 changes not committed")
        #expect(sampleWorktrees[1].caption == "portfolio, detached")
    }

    @Test
    func `each worktree says what only it has, and that removing it asks and moves it to the Trash`() {
        func words(_ index: Int) -> String { sampleWorktrees[index].whatHappens }
        let asks = " Pengki lists all you would lose and asks, then moves the worktree to the Trash."
        #expect(words(0) == "It has 15 changes not committed." + asks)
        var one = sampleWorktrees[0]
        one.changes = 1
        #expect(one.whatHappens == "It has a change not committed." + asks)
        #expect(words(1).contains("A branch already holds its commits, so nothing committed is lost."))
        #expect(words(2).contains("The branch javi/feature-with-a-long-branch-name stays in the repository"))
        #expect(words(3) == "It has commits on no branch." + asks)
        #expect(words(4) == "It's locked with git worktree lock." + asks)
    }

    @Test
    func `a worktree with another disk in it, or that may have one, says so and shows no command`() {
        let disk = GitWorktree(named: "disk", mountedDisks: ["build/mnt"])
        #expect(disk.whatHappens == "Another disk is mounted in it, at build/mnt, and removing it would delete that "
            + "disk's files too. Eject the disk, and it can go.")
        let unknown = GitWorktree(named: "unknown", mountedDisks: nil)
        #expect(unknown.whatHappens == "Pengki couldn't check whether another disk is mounted in it. "
            + "It looks again before removing it.")
        #expect([disk, unknown, sampleWorktrees[0], sampleWorktrees[2]].map(\.showsCommand)
            == [false, false, false, true])
    }

    @Test
    func `a worktree with an archive or a repository in its build folders names it`() {
        let archive = GitWorktree(named: "archive", archive: "build/App.xcarchive", innerRepository: "build/kit")
        #expect(archive.caption == "Holds an Xcode archive, build/App.xcarchive")
        #expect(archive.whatHappens.hasPrefix("It holds an Xcode archive, build/App.xcarchive. Pengki lists all"))
        let repository = GitWorktree(named: "repository", innerRepository: "node_modules/kit")
        #expect(repository.caption == "Holds a git repository, node_modules/kit")
        #expect(repository.whatHappens.hasPrefix("It holds a git repository, node_modules/kit. Pengki lists all"))
        // Not looked all through, or in a scan saved before Pengki looked.
        for sawAll in [false, nil] {
            let unknown = GitWorktree(named: "unknown", sawAll: sawAll)
            #expect(unknown.caption == "Couldn't look all through it")
            #expect(unknown.whatHappens.hasPrefix("Pengki couldn't look all through it. Pengki lists all"))
        }
    }

    @Test
    func `a worktree holding files git ignores says so and lists them`() {
        let env = GitWorktree(named: "env", ignoredFiles: [".env"])
        #expect(env.whatHappens.hasPrefix("It holds a file git ignores."))
        #expect(env.ignoredFilesList == ".env")
        let two = GitWorktree(named: "two", ignoredFiles: [".env", ".idea/"])
        #expect(two.whatHappens.hasPrefix("It holds 2 files git ignores."))
        #expect(two.ignoredFilesList == ".env\n.idea/")
        #expect(sampleWorktrees[2].ignoredFilesList == nil)
        // A scan saved before Pengki looked can't say.
        var unknown = sampleWorktrees[2]
        unknown.ignoredFiles = nil
        #expect(unknown.wouldLose == "Couldn't check it for changes")
        #expect(unknown.whatHappens.hasPrefix("Git couldn't say whether it has changes."))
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
    func `VoiceOver hears a row's name, size, flag and what it would lose`() {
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
