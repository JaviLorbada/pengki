/// What a walk through a build folder found that keeps it.
struct KeepReasons: Sendable {
    /// The first git repository that counts.
    private(set) var repository: String?
    /// The first Xcode archive.
    private(set) var archive: String?

    var isEmpty: Bool {
        self.repository == nil && self.archive == nil
    }

    /// Notes what `search` makes of an entry in `folder`, and says whether it
    /// is the first repository or archive.
    mutating func note(_ entry: FileTree.Entry, in folder: String, search: RepositorySearch) -> Bool {
        if self.repository == nil, let found = search.repository(at: entry, in: folder) {
            self.repository = found
            return true
        }
        if self.archive == nil, let found = search.archive(at: entry) {
            self.archive = found
            return true
        }
        return false
    }
}
