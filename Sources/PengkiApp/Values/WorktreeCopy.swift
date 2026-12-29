import Foundation
import PengkiKit

/// The words the Worktrees screen and the removal sheet use for a worktree.
extension GitWorktree {
    /// What its row says after its name: what removing it would lose, "Holds
    /// .env, which git ignores", or else its repository and branch, "Atlas, fix-login".
    var caption: String {
        self.wouldLose ?? "\(self.repositoryName), \(self.branch ?? "detached")"
    }

    /// When its last commit was: "committed 2026-10-19". Without a date it
    /// claims nothing: git may have failed to say.
    var lastCommitText: String {
        self.lastCommit.map { "committed \(DayFormat.utc($0))" } ?? "last commit unknown"
    }

    /// What removing it does, after what only it has.
    var whatHappens: String {
        if let disks = self.mountedDisks, let note = MountedDiskNote(disks).text {
            return note
        }
        if let held = self.held {
            return "\(held) Pengki lists all you would lose and asks, then moves the worktree to the Trash."
        }
        if self.mountedDisks == nil {
            return "Pengki couldn't check whether another disk is mounted in it. It looks again before removing it."
        }
        let kept = self.branch.map { "The branch \($0) stays in the repository" }
            ?? "A branch already holds its commits"
        return "Git removes the folder, with the dependencies and build output in it. \(kept), so nothing "
            + "committed is lost."
    }

    /// Whether to show the command that removes it: git refuses one with
    /// something to lose, and would empty another disk mounted in it.
    var showsCommand: Bool {
        self.wouldLose == nil
    }

    private var held: String? {
        if self.isLocked {
            return "It's locked with git worktree lock."
        }
        if let archive {
            return "It holds an Xcode archive, \(archive)."
        }
        if let innerRepository {
            return "It holds a git repository, \(innerRepository)."
        }
        guard let changes, let ignoredFiles else {
            return "Git couldn't say whether it has changes."
        }

        if changes > 0 {
            return "It has \(changes == 1 ? "a change" : "\(changes) changes") not committed."
        }
        if !ignoredFiles.isEmpty {
            return "It holds \(ignoredFiles.count == 1 ? "a file" : "\(ignoredFiles.count) files") git ignores."
        }
        if !self.commitsKept {
            return "It has commits on no branch."
        }
        return self.sawAll == true ? nil : "Pengki couldn't look all through it."
    }

    /// "45 days unchanged" once it has gone `staleDays` or more without a
    /// commit, counted as the other screens' flags count; a commit is all its
    /// date says, so it claims no more. Nil for a recent one, one without a
    /// commit, and one with changes not committed, which may be newer.
    func badge(staleDays: Int, now: Date = Date()) -> String? {
        guard self.changes == 0, let lastCommit else {
            return nil
        }

        let days = Int((now.timeIntervalSince(lastCommit) / (24 * 3600)).rounded(.down))
        return days >= staleDays ? DaysUnused(days, isUse: false).text : nil
    }

    /// What VoiceOver says for its row: its name, size, flag and what removing
    /// it would lose.
    func accessibilityLabel(staleDays: Int, now: Date = Date()) -> String {
        [
            self.name,
            SizeText.of(kilobytes: self.kilobytes),
            self.badge(staleDays: staleDays, now: now),
            self.wouldLose,
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    /// The files git ignores that only it has, a line each; nil when none.
    var ignoredFilesList: String? {
        guard let ignoredFiles, !ignoredFiles.isEmpty else {
            return nil
        }

        return ignoredFiles.joined(separator: "\n")
    }
}

/// The words the Worktrees screen uses for its list.
extension [GitWorktree] {
    /// Said under the list: what Remove does, the same whatever it holds.
    var removalRule: String {
        "Remove Worktree keeps the branch. If only the worktree has something, such as changes not committed, files "
            + "git ignores or commits on no branch, Pengki lists it and asks, then moves the worktree to the Trash. "
            + "Build output and dependencies don't count."
    }
}
