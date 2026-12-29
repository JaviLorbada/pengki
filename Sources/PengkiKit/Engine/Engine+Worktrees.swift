/// Removing a git worktree. A scan never does; only an explicit request.
extension Engine {
    /// What removing `worktree` would lose now, for the question; nil when
    /// it can't be removed: git no longer lists it, or it left the home folder.
    public func loss(of worktree: GitWorktree) async -> WorktreeLoss? {
        guard let entry = await self.entry(of: worktree) else {
            return nil
        }

        return await self.loss(of: entry)
    }

    /// Removes a git worktree with `git worktree remove`, never forced, the
    /// command the report shows, and only when it has nothing to lose, looked
    /// at again right before. Git keeps its branch.
    public func removeWorktree(_ worktree: GitWorktree) async -> WorktreeRemoval {
        guard let entry = await self.entry(of: worktree) else {
            return .failed
        }

        let loss = await self.loss(of: entry)
        guard loss.mountedDisks == [] else {
            return .holdsDisks(loss.mountedDisks)
        }

        // The path as git lists it, which is how git finds the worktree.
        guard loss.isNothing, await self.tools.git.removeWorktree(entry.path, from: worktree.repository) else {
            return .failed
        }

        return .removed
    }

    /// The worktree as git lists it, when both folders are inside the home
    /// folder and not symlinks. Never the repository's main working copy.
    private func entry(of worktree: GitWorktree) async -> GitWorktreeList.Entry? {
        guard let real = self.policy.safePath(worktree.path), self.policy.safePath(worktree.repository) != nil,
              let listing = await self.tools.git.worktreeList(in: worktree.repository)
        else {
            return nil
        }

        return GitWorktreeList(listing).linkedWorktrees.first {
            !$0.isPrunable && FileSystem.physicalDirectory($0.path)?.bytesEqual(real) ?? false
        }
    }

    /// Where other disks are mounted in the worktree: git would empty those too.
    /// Nil when macOS can't tell.
    private func mountedDisks(in path: String) -> [String]? {
        try? self.disks.disks(in: FileSystem.physicalDirectory(path) ?? path)
    }

    private func loss(of entry: GitWorktreeList.Entry) async -> WorktreeLoss {
        let git = self.tools.git
        let status = await git.status(in: entry.path).map { GitStatus($0) }
        let gitFolder = GitFile("\(entry.path)/.git")?.gitFolder ?? ""
        return await WorktreeLoss(
            changedFiles: status?.changedFiles,
            ignoredFiles: status?.ignoredFiles,
            commits: entry.branch == nil ? git.commitsOnNoBranch(in: entry.path) : 0,
            hasSubmodules: FileSystem.isDirectory("\(gitFolder)/modules"),
            lock: entry.isLocked ? FileSystem.gitText(of: "\(gitFolder)/locked") ?? "" : nil,
            // Last, as close as it gets to the folder going.
            mountedDisks: self.mountedDisks(in: entry.path),
        )
    }
}
