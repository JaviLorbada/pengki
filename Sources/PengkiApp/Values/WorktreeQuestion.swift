import PengkiKit

/// What Pengki asks before a worktree goes. With nothing to lose, git removes
/// it. Otherwise it names all that only the worktree has, and moves it to the
/// Trash. One with another disk mounted in it can't go: it says why.
struct WorktreeQuestion: Equatable, Identifiable {
    let worktree: GitWorktree
    let loss: WorktreeLoss
    /// Whether it was asked already, and the worktree got more since.
    var isAgain = false

    /// The worktree's, so asking again changes the open sheet.
    var id: String {
        self.worktree.id
    }

    /// Whether going on is offered. Emptying the Trash would delete another
    /// disk's files, and those can't come back.
    var canGo: Bool {
        self.loss.mountedDisks == []
    }

    /// Whether an alert says it all. More than one thing to lose, or more than
    /// three archives or repositories, which are all named, needs the room of a
    /// sheet: an alert is narrow, and each line of a list would wrap.
    var isBrief: Bool {
        self.lines.count < 2 && max(self.loss.archives.count, self.loss.repositories.count) <= 3
    }

    var title: String {
        let name = self.worktree.title
        guard self.canGo else {
            return self.loss.mountedDisks == nil ? "\(name) can't go right now" : "Eject the disk in \(name) first"
        }

        if self.loss.isNothing {
            return "Remove \(name)?"
        }
        return self.isAgain ? "\(name) holds more now. Move it to the Trash?" : "Move \(name) to the Trash?"
    }

    /// Nil when it can't go. From the Trash it can be put back, whatever it
    /// holds. With nothing to lose, git makes it again from its branch.
    var action: QuestionAction? {
        guard self.canGo else {
            return nil
        }

        return QuestionAction(title: self.loss.isNothing ? "Remove" : "Move to Trash", outcome: .canComeBack)
    }

    /// What the alert says.
    var text: String {
        guard self.canGo else {
            return self.consequence
        }
        guard !self.loss.isNothing else {
            return "This frees \(self.size). " + (self.worktree.branch == nil
                ? "A branch already holds its commits."
                : "The branch stays, with all its commits.")
        }

        return (self.lines.map(\.sentence) + [self.consequence]).joined(separator: " ")
    }

    var consequence: String {
        MountedDiskNote(self.loss.mountedDisks).text
            ?? "This frees \(self.size) once you empty the Trash. Until then, you can put it back."
    }

    /// Why it is still there after going on.
    var failure: String {
        self.loss.isNothing
            ? "Git didn't remove \(self.worktree.title). It may have changed since it was listed; run the command in "
                + "Terminal to see why."
            : "Couldn't move \(self.worktree.title) to the Trash, so it stays as it was."
    }

    /// Each thing only the worktree has, when it can go.
    var lines: [WorktreeLossLine] {
        guard self.canGo else {
            return []
        }

        return [
            self.changes, self.ignored, self.archives, self.repositories, self.commits, self.submodules, self.lock,
            self.unknown,
        ]
        .compactMap(\.self)
    }

    private var size: String {
        SizeText.of(kilobytes: self.worktree.kilobytes)
    }

    private var changes: WorktreeLossLine? {
        guard let files = self.loss.changedFiles, !files.isEmpty else {
            return nil
        }

        let count = files.count == 1 ? "1 change" : "\(files.count) changes"
        let names = self.names(files.map(self.changed))
        return .init(
            title: "\(count) not committed",
            detail: names,
            sentence: "It holds \(count) you never committed: \(names).",
        )
    }

    /// "scratch/ (240 files)" for a new folder, which counts as one change.
    private func changed(_ path: String) -> String {
        guard path.hasSuffix("/") else {
            return path
        }

        let count = (self.loss.newFiles ?? []).count { $0.hasPrefix(path) && $0 != path }
        return count == 0 ? path : "\(path) (\(count == 1 ? "1 file" : "\(count) files"))"
    }

    private var ignored: WorktreeLossLine? {
        guard let files = IgnoredFiles(self.loss.ignoredFiles) else {
            return nil
        }

        let names = self.names(files.names)
        return files.names.count == 1
            ? .init(
                title: files.title,
                detail: names,
                sentence: "It holds \(names), which git ignores, so this may be the only copy.",
            )
            : .init(
                title: files.title,
                detail: names,
                sentence: "It holds \(files.title), so these may be the only copies: \(names).",
            )
    }

    private var archives: WorktreeLossLine? {
        let archives = self.loss.archives
        guard !archives.isEmpty else {
            return nil
        }

        let title = archives.count == 1 ? "1 Xcode archive" : "\(archives.count) Xcode archives"
        return .init(
            title: title,
            detail: archives.joined(separator: "\n"),
            sentence: "It holds \(title), and with \(archives.count == 1 ? "it" : "them") the symbols that make crash "
                + "reports readable: \(CleanPrompt.names(archives)).",
        )
    }

    private var repositories: WorktreeLossLine? {
        let repositories = self.loss.repositories
        guard !repositories.isEmpty else {
            return nil
        }

        let title = repositories.count == 1 ? "1 git repository" : "\(repositories.count) git repositories"
        return .init(
            title: title,
            detail: repositories.joined(separator: "\n"),
            sentence: "It holds \(title), with any work in \(repositories.count == 1 ? "it" : "them"): "
                + "\(CleanPrompt.names(repositories)).",
        )
    }

    private var commits: WorktreeLossLine? {
        guard let commits = self.loss.commits, commits > 0 else {
            return nil
        }

        let title = "\(commits == 1 ? "1 commit" : "\(commits) commits") on no branch"
        let kept = "A new branch in \(self.worktree.repositoryName) keeps \(commits == 1 ? "it" : "them")."
        return .init(title: title, detail: kept, sentence: "It holds \(title). \(kept)")
    }

    private var submodules: WorktreeLossLine? {
        self.loss.hasSubmodules
            ? .init(
                title: "Submodules",
                detail: "With any commits made in them.",
                sentence: "It holds submodules, with any commits made in them.",
            )
            : nil
    }

    private var lock: WorktreeLossLine? {
        self.loss.lock.map { lock in
            let detail = "Something may be using it." + (lock.isEmpty ? "" : " Git's reason: “\(lock)”.")
            return .init(title: "A lock", detail: detail, sentence: "It's locked. \(detail)")
        }
    }

    private var unknown: WorktreeLossLine? {
        let loss = self.loss
        let gitKnows = loss.changedFiles != nil && loss.newFiles != nil && loss.ignoredFiles != nil
            && loss.commits != nil
        guard !gitKnows || !loss.sawAll else {
            return nil
        }

        let short = gitKnows ? "Pengki couldn't look all through it." : "Git couldn't say all it holds."
        let commits = self.loss.commits == nil
            ? " Commits on no branch may be lost once you empty the Trash."
            : ""
        let detail = "\(short) It may have work that's nowhere else.\(commits)"
        return .init(title: "Maybe more", detail: detail, sentence: detail)
    }

    /// The first three files, and how many more: there can be hundreds.
    private func names(_ files: [String]) -> String {
        let rest = files.count - 3
        return CleanPrompt.names(rest > 0 ? files.prefix(3) + ["\(rest) more"] : files)
    }
}
