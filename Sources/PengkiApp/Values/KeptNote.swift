import PengkiKit

/// What a clean's question says of the kept folders it takes, whose git
/// repositories, or the commits of worktrees made from the clones in them, go
/// too: one folder by name, several by count, and every worktree by where it is.
struct KeptNote {
    /// "Ledger/.build holds a git repository, Tool: its edits and commits go
    /// too."; empty when the clean takes none.
    let text: String

    /// The kept folders among `parts` of `result`, in their order.
    /// - Parameter tilde: writes a path with a `~` for the home.
    init(_ parts: [ItemPart], of result: ItemResult, tilde: (String) -> String) {
        self.init(parts.flatMap(result.keptFolders).map { Line($0, of: result, tilde: tilde) })
    }

    /// Every kept folder of `results`, cleaned whole.
    init(wholes results: [ItemResult], tilde: (String) -> String) {
        self.init(results.flatMap { result in
            (result.kept ?? []).map { Line($0, of: result, tilde: tilde) }
        })
    }

    private init(_ lines: [Line]) {
        let repositories = lines.filter { $0.worktrees == nil }
        let clones = lines.filter { $0.worktrees?.isEmpty == false }
        // One by itself says it with its worktrees.
        let unread = lines.filter { $0.worktrees?.isEmpty == true || $0.isUnread && clones.count > 1 }
        let worktrees = CleanPrompt.names(clones.flatMap { $0.worktrees ?? [] })
        let sentence = { (lines: [Line], several: String, what: String) -> String? in
            guard let first = lines.first else {
                return nil
            }

            return "\(lines.count == 1 ? first.text : "\(lines.count) folders \(several)"): \(what) go too."
        }
        let edits = "\(repositories.count == 1 ? "its" : "their") edits and commits"
        let sentences = [
            sentence(repositories, "hold a git repository", edits),
            sentence(clones, "have the commits of git worktrees, \(worktrees)", "they"),
            sentence(unread, "couldn't be read whole, and may have a git worktree's commits", "they"),
        ]
        self.text = sentences.compactMap(\.self).joined(separator: " ")
    }

    /// One folder.
    private struct Line {
        /// "Ledger/.build holds a git repository, Tool".
        let text: String
        /// As in `KeptFolder`, each with a `~`.
        let worktrees: [String]?
        /// Whether part of it couldn't be read.
        let isUnread: Bool

        init(_ folder: KeptFolder, of result: ItemResult, tilde: (String) -> String) {
            let subject = result.subject(of: folder)
            self.text = "\(subject.text) \(folder.keptBecause(plural: subject.plural, tilde: tilde))"
            self.worktrees = folder.worktrees?.map(tilde)
            self.isUnread = folder.unread != nil
        }
    }
}
