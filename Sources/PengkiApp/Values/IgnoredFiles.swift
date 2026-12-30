/// The files git ignores that only a worktree has, in the words its question
/// and the inspector share: "2 files git ignores", over their names.
struct IgnoredFiles: Equatable {
    let names: [String]

    /// Nil when there are none, or git couldn't say.
    init?(_ names: [String]?) {
        guard let names, !names.isEmpty else {
            return nil
        }

        self.names = names
    }

    var title: String {
        self.names.count == 1 ? "1 file git ignores" : "\(self.names.count) files git ignores"
    }
}
