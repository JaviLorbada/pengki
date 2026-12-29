/// One thing only a worktree has: "2 files git ignores" over ".env and
/// .idea/" in the sheet, and a sentence in the alert.
struct WorktreeLossLine: Equatable, Identifiable {
    let title: String
    let detail: String
    let sentence: String

    var id: String {
        self.title
    }
}
