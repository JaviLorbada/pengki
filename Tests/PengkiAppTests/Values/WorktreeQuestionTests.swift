import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The question before a worktree goes")
struct WorktreeQuestionTests {
    private let size = SizeText.of(kilobytes: 623_000)

    private func question(_ loss: WorktreeLoss, isAgain: Bool = false) -> WorktreeQuestion {
        WorktreeQuestion(worktree: GitWorktree(named: "try-cache"), loss: loss, isAgain: isAgain)
    }

    @Test
    func `with nothing to lose it says what it frees and that the branch stays`() {
        let question = self.question(WorktreeLoss())
        #expect(question.title == "Remove try-cache?")
        #expect(question.text == "This frees \(self.size). The branch stays, with all its commits.")
        #expect(question.action == QuestionAction(title: "Remove", outcome: .canComeBack) && question.isBrief)
        let detached = WorktreeQuestion(worktree: GitWorktree(named: "old", detached: true), loss: WorktreeLoss())
        #expect(detached.text == "This frees \(self.size). A branch already holds its commits.")
    }

    @Test(arguments: [
        (WorktreeLoss(changedFiles: ["README"]), "It holds 1 change you never committed: README."),
        (
            WorktreeLoss(changedFiles: ["README", "a.swift", "b.swift", "c.swift", "d.swift"]),
            "It holds 5 changes you never committed: README, a.swift, b.swift and 2 more.",
        ),
        (
            WorktreeLoss(
                changedFiles: ["README", "scratch/", "one/", "inner/"],
                newFiles: ["inner/", "one/a", "scratch/a", "scratch/deep/b"],
            ),
            "It holds 4 changes you never committed: README, scratch/ (2 files), one/ (1 file) and 1 more.",
        ),
        (
            WorktreeLoss(changedFiles: ["inner/"], newFiles: ["inner/"]),
            "It holds 1 change you never committed: inner/.",
        ),
        (
            WorktreeLoss(ignoredFiles: [".env"]),
            "It holds .env, which git ignores, so this may be the only copy.",
        ),
        (
            WorktreeLoss(ignoredFiles: [".env", ".idea/"]),
            "It holds 2 files git ignores, so these may be the only copies: .env and .idea/.",
        ),
        (
            WorktreeLoss(archives: ["build/App.xcarchive"]),
            "It holds 1 Xcode archive, and with it the symbols that make crash reports readable: build/App.xcarchive.",
        ),
        (
            WorktreeLoss(repositories: ["build/api", "build/kit"]),
            "It holds 2 git repositories, with any work in them: build/api and build/kit.",
        ),
        (WorktreeLoss(sawAll: false), "Pengki couldn't look all through it. It may have work that's nowhere else."),
        (WorktreeLoss(commits: 1), "It holds 1 commit on no branch. A new branch in portfolio keeps it."),
        (WorktreeLoss(commits: 3), "It holds 3 commits on no branch. A new branch in portfolio keeps them."),
        (WorktreeLoss(hasSubmodules: true), "It holds submodules, with any commits made in them."),
        (WorktreeLoss(lock: ""), "It's locked. Something may be using it."),
        (WorktreeLoss(lock: "a build"), "It's locked. Something may be using it. Git's reason: “a build”."),
        (WorktreeLoss(changedFiles: nil), "Git couldn't say all it holds. It may have work that's nowhere else."),
        (WorktreeLoss(ignoredFiles: nil), "Git couldn't say all it holds. It may have work that's nowhere else."),
        (
            WorktreeLoss(commits: nil),
            "Git couldn't say all it holds. It may have work that's nowhere else. "
                + "Commits on no branch may be lost once you empty the Trash.",
        ),
    ])
    func `with one thing to lose an alert names it, and says that it can be put back`(
        loss: WorktreeLoss,
        sentence: String,
    ) {
        let question = self.question(loss)
        #expect(question.isBrief)
        #expect(question.title == "Move try-cache to the Trash?")
        #expect(
            question.text == "\(sentence) This frees \(self.size) once you empty the Trash. Until then, you can put it "
                + "back.",
        )
        #expect(question.action == QuestionAction(title: "Move to Trash", outcome: .canComeBack))
        #expect(question.failure == "Couldn't move try-cache to the Trash, so it stays as it was.")
    }

    @Test
    func `files in a new folder that git couldn't list are said to be unknown`() {
        let question = self.question(WorktreeLoss(changedFiles: ["scratch/"], newFiles: nil))
        #expect(question.lines.map(\.title) == ["1 change not committed", "Maybe more"])
        #expect(question.lines.first?.detail == "scratch/")
    }

    @Test
    func `another disk in it is all it says, however much else is there, and nothing goes on from it`() {
        let held = self.question(WorktreeLoss(changedFiles: ["README"], lock: "", mountedDisks: ["build/mnt"]))
        #expect(!held.canGo && held.action == nil && held.isBrief && held.lines.isEmpty)
        #expect(held.title == "Eject the disk in try-cache first")
        let reason = "Another disk is mounted in it, at build/mnt, and removing it would delete that disk's files "
            + "too. Eject the disk, and it can go."
        #expect(held.text == reason && held.consequence == reason)

        let two = self.question(WorktreeLoss(mountedDisks: ["a", "b"]), isAgain: true)
        #expect(two.text == "Other disks are mounted in it, at a and b, and removing it would delete their files too. "
            + "Eject them, and it can go.")

        let unknown = self.question(WorktreeLoss(mountedDisks: nil))
        #expect(!unknown.canGo && unknown.title == "try-cache can't go right now")
        #expect(unknown.text == "Pengki couldn't check whether another disk is mounted in it, and removing it would "
            + "delete that disk's files too. Try again in a moment.")
        #expect(self.question(WorktreeLoss()).canGo)
    }

    @Test
    func `every archive and repository is named, in the sheet when there are more than three`() throws {
        let names = (1...4).map { "build/\($0)" }
        for count in 3...4 {
            let some = Array(names.prefix(count))
            for loss in [WorktreeLoss(archives: some), WorktreeLoss(repositories: some)] {
                let question = self.question(loss, isAgain: true)
                let line = try #require(question.lines.first)
                #expect(question.isBrief == (count == 3))
                #expect(some.allSatisfy { line.detail.contains($0) && line.sentence.contains($0) })
            }
        }
        #expect(self.question(WorktreeLoss(changedFiles: names)).isBrief)
    }

    @Test
    func `with more it lists each, for the sheet`() {
        let question = self.question(WorktreeLoss(
            changedFiles: ["README"],
            ignoredFiles: [".env", ".idea/"],
            commits: 2,
            archives: ["build/App.xcarchive"],
            repositories: ["build/api"],
            hasSubmodules: true,
            lock: "a build",
        ), isAgain: true)
        #expect(!question.isBrief)
        #expect(question.title == "try-cache holds more now. Move it to the Trash?")
        #expect(question.lines.map(\.title) == [
            "1 change not committed", "2 files git ignores", "1 Xcode archive", "1 git repository",
            "2 commits on no branch", "Submodules", "A lock",
        ])
        #expect(question.lines.map(\.detail) == [
            "README", ".env and .idea/", "build/App.xcarchive", "build/api",
            "A new branch in portfolio keeps them.", "With any commits made in them.",
            "Something may be using it. Git's reason: “a build”.",
        ])
    }
}
