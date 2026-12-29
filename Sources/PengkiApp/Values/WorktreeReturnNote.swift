import PengkiKit

/// What the Worktrees screen says of worktrees Put Back couldn't bring all
/// the way back; nil when each is as it was.
struct WorktreeReturnNote {
    let text: String?

    init(_ worktrees: [TrashedWorktree], _ returns: [WorktreeReturn]) {
        let pairs = zip(worktrees, returns)
        let left = pairs.filter { $0.1 == .failed }.map(\.0.worktree.title)
        let replaced = pairs.filter { $0.1 == .replaced }.map(\.0.worktree.title)
        let missing = pairs.filter { $0.1 == .missing }.map(\.0.worktree.title)
        let incomplete = pairs.filter { $0.1 == .incomplete }.map(\.0.worktree.title)
        let forgotten = pairs.filter { $0.1 == .forgotten }.map(\.0.worktree.title)
        var sentences: [String] = []
        // In the words `CleanNotice` has for folders.
        if !replaced.isEmpty {
            sentences.append(
                "Something new is in the same place, and Pengki never replaces it. Still in the Trash: "
                    + "\(CleanPrompt.names(replaced)).",
            )
        }
        if !missing.isEmpty {
            sentences.append("No longer in the Trash, so Pengki can't put back: \(CleanPrompt.names(missing)).")
        }
        if !left.isEmpty {
            sentences.append("Couldn't put back \(CleanPrompt.names(left)). Look in the Trash, unless it was emptied.")
        }
        if !incomplete.isEmpty {
            sentences.append(
                "\(CleanPrompt.names(incomplete)): the files are back, but the branch or lock may not be: the branch "
                    + "moved on or is in use, or git didn't answer.",
            )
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
