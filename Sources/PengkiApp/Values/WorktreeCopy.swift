import Foundation
import PengkiKit

/// The words the Worktrees screen and the removal sheet use for a worktree.
extension GitWorktree {
    /// What its row says after its name: why it stays, "Holds .env, which
    /// git ignores", or else its repository and branch, "Atlas, fix-login".
    var caption: String {
        self.keptBecause ?? "\(self.repositoryName), \(self.branch ?? "detached")"
    }

    /// When its last commit was: "committed 2026-10-19". Without a date it
    /// claims nothing: git may have failed to say.
    var lastCommitText: String {
        self.lastCommit.map { "committed \(DayFormat.utc($0))" } ?? "last commit unknown"
    }

    /// What removing it does, or why Pengki keeps it.
    var whatHappens: String {
        if self.isLocked {
            return "It's locked with git worktree lock, so git keeps it until it's unlocked."
        }
        if let disks = self.mountedDisks, let note = MountedDiskNote(disks).text {
            return note
        }
        guard let changes, let ignoredFiles else {
            return "Git couldn't say whether it has changes, so it stays."
        }

        if changes > 0 {
            let count = changes == 1 ? "a change" : "\(changes) changes"
            let them = changes == 1 ? "it" : "them"
            return "It has \(count) not committed. Commit or discard \(them) in the worktree, and it can go."
        }
        if !ignoredFiles.isEmpty {
            let count = ignoredFiles.count == 1 ? "a file" : "\(ignoredFiles.count) files"
            let them = ignoredFiles.count == 1 ? "it" : "them"
            return "It holds \(count) git ignores, which removing it would delete. Move \(them) out of the "
                + "worktree or delete \(them), and it can go."
        }
        if !self.commitsKept {
            return "It has commits on no branch, which removing it would lose. Make a branch for them first."
        }
        if self.mountedDisks == nil {
            return "Pengki couldn't check whether another disk is mounted in it, so it stays. Scan again to check."
        }
        let kept = self.branch.map { "The branch \($0) stays in the repository" }
            ?? "A branch already holds its commits"
        return "Git removes the folder, with the dependencies and build output in it. \(kept), so nothing "
            + "committed is lost."
    }

    /// Whether to show the command that removes it: git would empty another
    /// disk mounted in it too.
    var showsCommand: Bool {
        self.mountedDisks == []
    }

    /// The removal sheet's title. One with another disk in it can't go.
    var removalTitle: String {
        guard let mountedDisks else {
            return "\(self.name) can't go right now"
        }

        return mountedDisks.isEmpty ? "Remove the worktree \(self.name)?" : "Eject the disk in \(self.name) first"
    }

    /// What the removal sheet says under its title.
    var removalText: String {
        MountedDiskNote(self.mountedDisks).text
            ?? "This frees \(SizeText.of(kilobytes: self.kilobytes)). \(self.whatHappens)"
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

    /// What VoiceOver says for its row: its name, size, flag and why it stays.
    func accessibilityLabel(staleDays: Int, now: Date = Date()) -> String {
        [
            self.name,
            SizeText.of(kilobytes: self.kilobytes),
            self.badge(staleDays: staleDays, now: now),
            self.keptBecause,
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    /// The files git ignores that keep it, a line each; nil when none do.
    var ignoredFilesList: String? {
        guard let ignoredFiles, !ignoredFiles.isEmpty else {
            return nil
        }

        return ignoredFiles.joined(separator: "\n")
    }
}

/// The words the Worktrees screen uses for its list.
extension [GitWorktree] {
    /// Said under the list: when Remove runs, the same whatever it holds.
    var removalRule: String {
        "Remove keeps the branch and runs only when there's nothing to lose: no changes waiting to be committed, "
            + "no files git ignores other than build output and dependencies, and every commit on a branch."
    }
}
