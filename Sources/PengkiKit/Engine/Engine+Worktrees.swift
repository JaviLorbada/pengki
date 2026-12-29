import Foundation

/// Removing a git worktree. A scan never does; only an explicit request.
extension Engine {
    /// What removing `worktree` would lose now, for the question; nil when
    /// it can't be removed: git no longer lists it, or it left the home folder.
    public func loss(of worktree: GitWorktree) async -> WorktreeLoss? {
        guard let entry = await self.entry(of: worktree) else {
            return nil
        }

        return await self.loss(of: entry, status: self.status(of: entry))
    }

    /// Removes a worktree someone was asked about, with `accepted` all they
    /// were told it holds. It looks again first, and one that holds more stays.
    /// So does one with another disk mounted in it, whatever was accepted: git
    /// would empty that disk, and so would emptying the Trash.
    ///
    /// One with nothing to lose goes with `git worktree remove`, never forced.
    /// Any other moves to the Trash, since what only it holds can't come from
    /// anywhere else. Git's own record of it stays, and git drops it in about
    /// three months, as for any worktree whose folder is gone. Until then the
    /// folder is a worktree again wherever it is put back, with what was
    /// staged and any submodule. A branch is made for commits no other holds,
    /// and the one it had checked out is free for others.
    public func removeWorktree(
        _ worktree: GitWorktree,
        accepting accepted: WorktreeLoss = WorktreeLoss(),
    ) async -> WorktreeRemoval {
        guard let real = self.policy.safePath(worktree.path), let approved = FileID(real),
              let entry = await self.entry(of: worktree)
        else {
            return .failed
        }

        let loss = await self.loss(of: entry, status: self.status(of: entry))
        guard loss.isCovered(by: accepted) else {
            return .holdsMore(loss)
        }
        guard !loss.isNothing else {
            // The path as git lists it, which is how git finds the worktree.
            return await self.tools.git.removeWorktree(entry.path, from: worktree.repository) ? .removed : .failed
        }

        let keptBranch = loss.commits == 0 ? nil : await self.keepCommits(of: worktree, in: entry.path)
        guard keptBranch != nil || (loss.commits ?? 0) == 0 else {
            return .failed
        }

        let removal = await self.trash(
            worktree, approved: approved, path: entry.path, keptBranch: keptBranch, accepting: accepted,
        )
        guard !removal.isGone, let keptBranch else {
            return removal
        }

        _ = await self.tools.git.make(.deleteBranch(keptBranch, worktree: entry.path))
        // Without that branch, its commits are to lose again.
        guard case .holdsMore = removal, let now = await self.loss(of: worktree) else {
            return removal
        }

        return .holdsMore(now)
    }

    /// Puts a worktree back from the Trash, as `putBack(_:)` does a folder,
    /// on the branch it had and locked if it was.
    public func putBack(_ trashed: TrashedWorktree) async -> WorktreeReturn {
        let folder = self.putBack(trashed.folder)
        guard !folder.restored.isEmpty else {
            return !folder.missing.isEmpty ? .missing : !folder.replaced.isEmpty ? .replaced : .failed
        }
        guard let real = self.linkedFolder(of: trashed.worktree) else {
            return .forgotten
        }

        let git = self.tools.git
        guard let listing = await git.worktreeList(in: trashed.worktree.repository) else {
            return .incomplete
        }
        guard let entry = self.entry(at: real, in: listing) else {
            return .forgotten
        }

        var isWhole = true
        if let branch = trashed.branch {
            isWhole = await self.takeBranch(branch, in: entry.path)
        }
        if let keptBranch = trashed.keptBranch {
            _ = await git.make(.deleteBranch(keptBranch, worktree: entry.path))
        }
        if let lock = trashed.lock {
            let isLocked = await git.make(.lock(entry.path, reason: lock, repository: trashed.worktree.repository))
            isWhole = isWhole && isLocked
        }
        return isWhole ? .back : .incomplete
    }

    /// Checks `branch` out in a worktree that is back, if it is still at the
    /// same commit. Switching to one that moved on would change the files, or
    /// what is staged. Whether git did.
    private func takeBranch(_ branch: String, in path: String) async -> Bool {
        let git = self.tools.git
        guard let head = await git.commit("HEAD", in: path),
              await git.commit("refs/heads/\(branch)", in: path) == head
        else {
            return false
        }

        return await git.make(.takeBranch(branch, worktree: path))
    }

    /// The worktree as git lists it; nil when git doesn't, or doesn't answer.
    private func entry(of worktree: GitWorktree) async -> GitWorktreeList.Entry? {
        guard let real = self.linkedFolder(of: worktree),
              let listing = await self.tools.git.worktreeList(in: worktree.repository)
        else {
            return nil
        }

        return self.entry(at: real, in: listing)
    }

    /// The worktree's folder, when it and the repository's are inside the home
    /// folder and not symlinks. Never one whose `.git` doesn't name that
    /// repository: git's list cuts a path at a line break, and another folder
    /// may have the name left.
    private func linkedFolder(of worktree: GitWorktree) -> String? {
        guard let real = self.policy.safePath(worktree.path),
              let repository = self.policy.safePath(worktree.repository),
              WorktreeScanner().repository(ofWorktree: real)?.bytesEqual(repository) == true
        else {
            return nil
        }

        return real
    }

    /// What git's list says of the worktree at `real`, never the repository's
    /// main working copy.
    private func entry(at real: String, in listing: String) -> GitWorktreeList.Entry? {
        GitWorktreeList(listing).linkedWorktrees.first {
            !$0.isPrunable && FileSystem.physicalDirectory($0.path)?.bytesEqual(real) ?? false
        }
    }

    /// Where other disks are mounted in the worktree; nil when macOS can't tell.
    private func mountedDisks(in path: String) -> [String]? {
        try? self.disks.disks(in: FileSystem.physicalDirectory(path) ?? path)
    }

    private func status(of entry: GitWorktreeList.Entry) async -> GitStatus? {
        await self.tools.git.status(in: entry.path).map { GitStatus($0) }
    }

    private func loss(of entry: GitWorktreeList.Entry, status: GitStatus?) async -> WorktreeLoss {
        let git = self.tools.git
        let newFiles = status?.hasNewFolder == true
            ? await git.newFiles(in: entry.path)?.split(separator: "\0").map(String.init)
            : []
        let gitFolder = GitFile("\(entry.path)/.git")?.gitFolder ?? ""
        let finds = await IgnoredFinds(in: entry.path, ignored: status?.ignored ?? [])
        return await WorktreeLoss(
            changedFiles: status?.changedFiles,
            newFiles: newFiles,
            ignoredFiles: status?.ignoredFiles,
            commits: entry.branch == nil ? git.commitsOnNoBranch(in: entry.path) : 0,
            archives: finds.archives,
            repositories: finds.repositories,
            sawAll: finds.sawAll,
            hasSubmodules: FileSystem.isDirectory("\(gitFolder)/modules"),
            lock: entry.isLocked ? FileSystem.gitText(of: "\(gitFolder)/locked") ?? "" : nil,
            // Last, as close as it gets to the folder going.
            mountedDisks: self.mountedDisks(in: entry.path),
        )
    }

    /// Moves a worktree to the Trash if it holds no more than was accepted.
    /// `keptBranch` was just made for its commits; `path` is as git lists it.
    private func trash(
        _ worktree: GitWorktree,
        approved: FileID,
        path: String,
        keptBranch: String?,
        accepting accepted: WorktreeLoss,
    ) async -> WorktreeRemoval {
        guard let real = self.linkedFolder(of: worktree) else {
            return .failed
        }

        let git = self.tools.git
        // Resolved while the folder is there: git may name it from the worktree.
        let gitFolder = GitFile("\(real)/.git").flatMap { FileSystem.physicalDirectory($0.gitFolder) }
        let isRenewed = await git.make(.renewIndex(worktree: path))
        guard isRenewed || gitFolder.map({ self.touch("\($0)/index") }) ?? false,
              let entry = await self.entry(of: worktree)
        else {
            return .failed
        }

        // Once more, as close as it gets to the folder going: something may
        // work in it still. A commit made since is on no branch, not even the
        // one just made. What comes after this look goes along unseen.
        let status = await self.status(of: entry)
        let loss = await self.loss(of: entry, status: status)
        guard loss.isCovered(by: accepted), (loss.commits ?? 0) == 0 else {
            return .holdsMore(loss)
        }

        let folder: CleanOutcome.Removed
        switch try? self.trash(real, approved: approved) {
        case let .removed(moved):
            folder = moved
        case let .kept(warning):
            return .kept(warning: warning)
        default:
            return .failed
        }

        if loss.lock != nil {
            _ = await git.make(.unlock(entry.path, repository: worktree.repository))
        }
        var left: String?
        // With an index git can't write, it couldn't take the branch back.
        if isRenewed, let branch = entry.branch, let gitFolder, status?.hasConflicts == false,
           !self.isHalfway(gitFolder),
           await git.make(.leaveBranch(gitFolder: gitFolder))
        {
            left = branch
        }
        return .trashed(TrashedWorktree(
            worktree: worktree,
            keptBranch: keptBranch,
            folder: folder,
            branch: left,
            lock: loss.lock,
        ))
    }

    /// Dates the index now, which is all git goes by to keep its record of a
    /// worktree whose folder is gone. For when git can't write the index, as
    /// with a lock left by one that crashed.
    private func touch(_ index: String) -> Bool {
        do {
            try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: index)
            return true
        } catch {
            return false
        }
    }

    /// Whether a merge, cherry-picks, reverts or patches wait in it to be
    /// done. Git wouldn't take the branch back until then, so it stays.
    private func isHalfway(_ gitFolder: String) -> Bool {
        ["MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "sequencer", "rebase-apply"].contains {
            FileSystem.existsOrIsSymlink("\(gitFolder)/\($0)")
        }
    }

    /// Makes a branch, `pengki-try-cache`, where the worktree is. Its name,
    /// or nil when git made none.
    private func keepCommits(of worktree: GitWorktree, in path: String) async -> String? {
        let name = "pengki-" + String(worktree.name.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
        for branch in [name] + (2...9).map({ "\(name)-\($0)" })
            where await self.tools.git.make(.makeBranch(branch, worktree: path))
        {
            return branch
        }
        return nil
    }
}
