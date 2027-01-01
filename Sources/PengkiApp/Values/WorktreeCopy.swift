import Foundation
import PengkiKit

/// The words the Worktrees screen and the removal's question use for a worktree.
extension GitWorktree {
    /// Its branch, which a person named; its folder without one.
    var title: String {
        self.branch ?? self.name
    }

    /// What removing it would lose, the first of it, as its row says it:
    /// ".env and 4 more, ignored by git". Nil when nothing.
    var loss: String? {
        if let disk = self.mountedDisks?.first {
            return "another disk, mounted at \(disk)"
        }
        guard !self.isLocked else {
            return "locked"
        }

        if let archive {
            return "an Xcode archive, \(archive)"
        }
        if let innerRepository {
            return "a git repository, \(innerRepository)"
        }
        if let ignoredLoss {
            return ignoredLoss
        }
        return self.wouldLose.map { "\($0.prefix(1).lowercased())\($0.dropFirst())" }
    }

    /// What a row says of the files git ignores, with no changes to say first.
    private var ignoredLoss: String? {
        guard self.changes == 0, let files = self.ignored?.names else {
            return nil
        }

        return "\(files[0])\(files.count == 1 ? "" : " and \(files.count - 1) more"), ignored by git"
    }

    /// `loss` for the inspector, which says the files git ignores on a line of
    /// their own: nil when they are all there is to say.
    var lossBesideIgnoredFiles: String? {
        self.loss == self.ignoredLoss ? nil : self.loss
    }

    /// What the inspector calls that: another disk's files are elsewhere too.
    var lossHeading: String {
        self.mountedDisks?.isEmpty == false ? "In the way" : "Only here"
    }

    /// What its line in the biggest things says after its name: what removing
    /// it would lose, or else its repository.
    var caption: String {
        self.loss ?? self.repositoryName
    }

    /// How long ago its last commit was: "committed 4 months ago". Without a
    /// date it claims nothing: git may have failed to say.
    func lastCommitText(now: Date) -> String {
        self.lastCommit.map { "committed \(TimeAgo(now: now).text($0))" } ?? "last commit unknown"
    }

    /// What removing it does.
    var whatHappens: String {
        if let disks = self.mountedDisks, let note = MountedDiskNote(disks).text {
            return note
        }
        guard self.mountedDisks != nil else {
            return "Pengki couldn't check whether another disk is mounted in it. It looks again before removing it."
        }
        guard self.wouldLose == nil else {
            return "It moves to the Trash with all it holds, and you can put it back until you empty it."
        }

        let kept = self.branch == nil
            ? "A branch already holds its commits."
            : "The branch stays in \(self.repositoryName), with all its commits."
        return "Git removes the folder, with the dependencies and build output in it. \(kept)"
    }

    /// Whether to show the command that removes it: git refuses one with
    /// something to lose, and would empty another disk mounted in it.
    var showsCommand: Bool {
        self.wouldLose == nil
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

    /// What VoiceOver says for its row: its name, size, last commit and what
    /// removing it would lose.
    func accessibilityLabel(staleDays: Int, now: Date = Date()) -> String {
        [
            self.title,
            SizeText.of(kilobytes: self.kilobytes),
            WorktreeCommit(self, now: now).text(staleDays: staleDays),
            self.loss,
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    /// The files git ignores that only it has; nil when none.
    var ignored: IgnoredFiles? {
        IgnoredFiles(self.ignoredFiles)
    }
}
