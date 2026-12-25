/// Whether a folder is, or holds, a git repository, asked before a clean
/// that would take its edits and commits too.
public enum RepositoryFinding: Sendable, Equatable {
    case notFound
    /// The folder itself is one.
    case isRepository
    /// One sits inside, at this path below the folder: the first found.
    case holds(String)
    /// The search was stopped, or couldn't read all of the folder, before it
    /// found one.
    case unknown
}
