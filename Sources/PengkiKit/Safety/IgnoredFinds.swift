import Dispatch

/// The Xcode archives and git repositories in a worktree that no branch has,
/// by their paths in it: they sit in what git ignores, mostly its build
/// folders, or are a `.git` made around files it tracks.
struct IgnoredFinds: Sendable {
    private(set) var archives: [String] = []
    private(set) var repositories: [String] = []
    /// Whether the walk read all of the worktree.
    let sawAll: Bool

    /// Looks all through the worktree at `folder`, on a GCD thread, as the
    /// measurer does.
    init(in folder: String, ignored: [String]) async {
        let search = RepositorySearch(skipsPackageClones: true, ignored: ignored)
        self = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: IgnoredFinds(in: folder, search: search))
            }
        }
    }

    private init(in folder: String, search: RepositorySearch) {
        var archives: [String] = []
        var repositories: [String] = []
        var reasons = KeepReasons()
        FileTree().walk(folder) { entry in
            _ = reasons.note(entry, in: folder, search: search)
            if let archive = search.archive(at: entry, in: folder) {
                archives.append(archive.removingPrefix("\(folder)/"))
            }
            if entry.kind != .directoryPost, let repository = search.repository(at: entry, in: folder) {
                repositories.append(repository.removingPrefix("\(folder)/"))
            }
            return .proceed
        }
        self.archives = archives.sortedBytewise()
        self.repositories = repositories.sortedBytewise()
        self.sawAll = reasons.sawAll
    }
}
