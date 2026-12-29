import PengkiKit

/// What the Worktrees screen says of worktrees Put Back couldn't bring all
/// the way back; nil when each is as it was.
struct WorktreeReturnNote {
    let text: String?

    init(_ worktrees: [TrashedWorktree], _ returns: [WorktreeReturn]) {
        let pairs = zip(worktrees, returns)
        let left = pairs.filter { $0.1 == .failed }.map(\.0.worktree.name)
        let forgotten = pairs.filter { $0.1 == .forgotten }.map(\.0.worktree.name)
        var sentences: [String] = []
        if !left.isEmpty {
            sentences.append("Couldn't put back \(CleanPrompt.names(left)). Look in the Trash, unless it was emptied.")
        }
        if !forgotten.isEmpty {
            sentences.append(
                "\(CleanPrompt.names(forgotten)): the files are back, but git no longer takes the folder for a "
                    + "worktree.",
            )
        }
        self.text = sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }
}
