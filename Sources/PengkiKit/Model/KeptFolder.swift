/// A build folder kept because it holds a git repository: the project's
/// repository ignores the folder, so it can't see that clone's edits or
/// commits. Or a cache of package clones with the commits of a git worktree.
/// It is measured like the folders the item lists.
public struct KeptFolder: Sendable, Equatable, Codable {
    /// The folder, resolved.
    public let path: String
    /// The first repository the walk found: the folder itself, or one inside
    /// it. In a cache, the first clone with a worktree.
    public let repository: String
    /// Its size, as `du -sk` prints it.
    public let kilobytes: Int64
    /// Where each worktree is whose commits are in a cache's clones, sorted.
    /// Nil for a build folder.
    public let worktrees: [String]?
    /// The folders in a cache that couldn't be read, so it may have the commits
    /// of more; nil when there are none.
    public let unread: [String]?

    public init(
        path: String,
        repository: String,
        kilobytes: Int64,
        worktrees: [String]? = nil,
        unread: [String]? = nil,
    ) {
        self.path = path
        self.repository = repository
        self.kilobytes = kilobytes
        self.worktrees = worktrees
        self.unread = unread
    }

    /// Where the repository sits in the folder, "lib/dependency"; nil when
    /// the folder is the repository.
    public var repositoryInside: String? {
        self.repository.bytesEqual(self.path) ? nil : self.repository.removingPrefix("\(self.path)/")
    }
}
