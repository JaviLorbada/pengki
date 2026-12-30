import Foundation

/// The linked git worktrees of the repositories in the project folders,
/// wherever the worktrees themselves are: git lists them all, so those a tool
/// keeps in a hidden folder of its own turn up too. A project folder of
/// worktrees works as well: each leads back to its repository, wherever that
/// is. Only worktrees and repositories inside the home folder are listed.
/// Listing changes nothing.
struct WorktreeScanner: ListingScanner {
    func scan(in context: ScanContext) async -> [GitWorktree] {
        var worktrees: [GitWorktree] = []
        for worktree in await self.linked(in: context).worktrees {
            if Task.isCancelled {
                break
            }
            await worktrees.append(self.describe(
                worktree.entry,
                real: worktree.real,
                repository: self.fromHome(worktree.repository, policy: context.policy),
                in: context,
            ))
        }
        return worktrees.sorted { $0.kilobytes > $1.kilobytes }
    }

    /// The worktrees git lists, asked once a scan: the search for build
    /// folders goes through them too.
    func linked(in context: ScanContext) async -> LinkedWorktrees {
        await context.linkedWorktrees.value {
            await self.ask(in: context)
        }
    }

    private func ask(in context: ScanContext) async -> LinkedWorktrees {
        let gits = await context.projects.gits().reduce(into: []) { $0.append($1) }
        let (repositories, hidden) = self.repositories(
            among: gits,
            under: context.projects.roots,
            policy: context.policy,
        )
        var seen: Set<String> = []
        var worktrees: [LinkedWorktrees.Worktree] = []
        var closed: [String] = []
        var missesSome = !hidden.isEmpty
        if context.config.searchesWorktrees {
            for folder in hidden {
                context.warn(
                    "Couldn't tell which repository \(context.policy.tilde(folder)) belongs to, "
                        + "so build folders in its worktrees may be missing.",
                )
            }
        }
        for repository in repositories {
            if Task.isCancelled {
                break
            }
            guard await self.mayHaveWorktrees(repository) else {
                continue
            }

            let listing = await context.tools.git.worktreeList(in: repository)
            if await self.mayMissWorktrees(repository, isListed: listing != nil) {
                missesSome = true
                if context.config.searchesWorktrees {
                    context.warn(
                        "Couldn't list the worktrees of \(context.policy.tilde(repository)), "
                            + "so build folders in them may be missing.",
                    )
                }
            }

            for entry in GitWorktreeList(listing ?? "").linkedWorktrees {
                // Git calls one it can't look into prunable, as one that is gone.
                if FileSystem.isClosedFolder(entry.path) {
                    closed.append(FileSystem.resolved(entry.path))
                }
                guard !entry.isPrunable, let real = context.policy.safePath(entry.path), seen.insert(real).inserted
                else {
                    continue
                }

                worktrees.append(.init(entry: entry, real: real, repository: repository))
            }
        }
        return LinkedWorktrees(
            worktrees: worktrees,
            closed: closed.filter(context.policy.isStrictlyInsideHome),
            missesSome: missesSome,
        )
    }

    /// Whether to ask git about a repository. Its files are read on a thread
    /// of their own, so that cancelling the scan ends it even while one can't
    /// be read, as it ends git. No once the scan is cancelled.
    private func mayHaveWorktrees(_ repository: String) async -> Bool {
        await DetachedRead {
            RepositoryFolder(path: repository).mayHaveLinkedWorktrees
        }.value() ?? false
    }

    /// Whether git's list, or its having none, may leave out worktrees of a
    /// repository, read the same way.
    private func mayMissWorktrees(_ repository: String, isListed: Bool) async -> Bool {
        await DetachedRead {
            let folder = RepositoryFolder(path: repository)
            return isListed ? folder.mayHideLinkedWorktrees : folder.mayMissLinkedWorktrees
        }.value() ?? false
    }

    /// The repositories to ask git about, each once, root by root, from
    /// the `.git` the project search found: folders holding a `.git`
    /// folder, and for a linked worktree, whose `.git` is a file, the
    /// repository it belongs to, when that is inside the home folder, as
    /// removing a worktree checks. Nothing inside either counts, nor inside
    /// the dependency and build folders the search keeps out of, where
    /// package checkouts would count as repositories. With them, the folders
    /// that don't say which repository is theirs.
    private func repositories(
        among gits: [String],
        under roots: [String],
        policy: PathPolicy,
    ) -> (toAsk: [String], hidden: [String]) {
        let stops = self.stops(among: gits, policy: policy)
        let folders = Set(stops.map(\.folder))
        var found: [String] = []
        var seen: Set<String> = []
        for root in roots {
            for stop in stops where "\(stop.folder)/".hasBytePrefix("\(root)/") {
                guard !self.isNested(stop.folder, in: folders, below: root),
                      let repository = stop.repository, seen.insert(repository).inserted
                else {
                    continue
                }

                found.append(repository)
            }
        }
        // The repository around one names it already.
        let hidden = gits.filter { !FileSystem.isSymlink($0) }.map(FileSystem.dirname).filter { folder in
            self.hidesRepository(folder, policy: policy)
                && !roots.contains { self.isNested(folder, in: folders, below: $0) }
        }
        return (found, hidden)
    }

    /// Whether something that can't be read keeps a folder, a worktree or
    /// maybe one, from leading to its repository in the home folder.
    private func hidesRepository(_ folder: String, policy: PathPolicy) -> Bool {
        guard RepositoryFolder(path: folder).isLinkedWorktree != nil else {
            return true
        }
        guard let file = GitFile("\(folder)/.git"), file.isLinkedWorktrees == true,
              self.repository(ofWorktree: folder) == nil
        else {
            return false
        }

        return FileSystem.lookupFailure(file.gitFolder, followingLinks: true) != nil
            && policy.isStrictlyInsideHome(FileSystem.resolved(file.gitFolder))
    }

    /// Each folder whose `.git` makes it a repository or a linked worktree,
    /// once, in the order the search found them, with the repository to ask:
    /// nil for a worktree whose repository is outside the home folder. A
    /// symlinked `.git` doesn't count.
    private func stops(among gits: [String], policy: PathPolicy) -> [(folder: String, repository: String?)] {
        var stops: [(folder: String, repository: String?)] = []
        var seen: Set<String> = []
        for git in gits where seen.insert(git).inserted && !FileSystem.isSymlink(git) {
            let folder = FileSystem.dirname(git)
            if FileSystem.isDirectory(git) {
                stops.append((folder, folder))
            } else if let repository = self.repository(ofWorktree: folder) {
                stops.append((folder, policy.safePath(repository)))
            }
        }
        return stops
    }

    /// Whether a folder is inside another of `folders`, below `root` or
    /// `root` itself, as a walk from `root` would have stopped at first.
    private func isNested(_ folder: String, in folders: Set<String>, below root: String) -> Bool {
        var parent = folder
        while parent.hasBytePrefix("\(root)/") {
            parent = FileSystem.dirname(parent)
            if folders.contains(parent) {
                return true
            }
        }
        return false
    }

    /// The repository a linked worktree belongs to, from the files git keeps:
    /// the worktree's `.git` file names its folder under the repository's
    /// `worktrees`, whose `commondir` leads back to the repository's git
    /// folder. That is `<repository>/.git`, or the repository itself when it
    /// is bare. Nil for any other `.git` file, a submodule's for one.
    func repository(ofWorktree folder: String) -> String? {
        guard let file = GitFile("\(folder)/.git"), file.isLinkedWorktrees == true else {
            return nil
        }

        let common = GitFile("\(file.gitFolder)/commondir", key: "")?.gitFolder
            ?? FileSystem.dirname(FileSystem.dirname(file.normalized))
        guard let real = FileSystem.physicalDirectory(common) else {
            return nil
        }

        return FileSystem.basename(real) == ".git" ? FileSystem.dirname(real) : real
    }

    /// A path under the resolved home folder, as git gives paths, from the
    /// home folder as `HOME` names it instead, so it shortens to `~`. The
    /// two differ when `HOME` goes through a symlink. The prefix is compared
    /// and dropped as bytes: a letter like ö takes two.
    func fromHome(_ path: String, policy: PathPolicy) -> String {
        guard !policy.home.bytesEqual(policy.homeReal), path.hasBytePrefix(policy.homeReal + "/") else {
            return path
        }

        return policy.home + path.removingPrefix(policy.homeReal)
    }

    func describe(
        _ entry: GitWorktreeList.Entry,
        real: String,
        repository: String,
        in context: ScanContext,
    ) async -> GitWorktree {
        let git = context.tools.git
        let status = await git.status(in: entry.path).map { GitStatus($0) }
        let refs = await git.refsContainingHead(in: entry.path)
        let time = await git.headCommitTime(in: entry.path)
        // In the walk that measures it, so a scan walks no worktree twice.
        let search = RepositorySearch(skipsPackageClones: true, ignored: status?.ignored ?? [])
        let measured = await context.measurer.measureOffPool(real, search: search, progress: nil)
        return GitWorktree(
            path: self.fromHome(entry.path, policy: context.policy),
            repository: repository,
            branch: entry.branch,
            kilobytes: measured.kilobytes,
            lastCommit: time.flatMap { TimeInterval($0) }.map { Date(timeIntervalSince1970: $0) },
            changes: status?.changes,
            ignoredFiles: status?.ignoredFiles,
            commitsKept: entry.branch != nil || !(refs ?? "").isEmpty,
            isLocked: entry.isLocked,
            mountedDisks: try? MountedDisks(reader: context.dependencies.mounts).disks(in: real),
            archive: measured.archives.first?.removingPrefix("\(real)/"),
            innerRepository: measured.repository?.removingPrefix("\(real)/"),
            sawAll: measured.searchedAll,
        )
    }
}
