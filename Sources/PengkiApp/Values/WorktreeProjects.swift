import Foundation
import PengkiKit

/// The worktrees listed by the repository they belong to.
struct WorktreeProjects: Equatable {
    /// Every project, the one with the most in its worktrees first.
    let all: [WorktreeProject]

    init(_ worktrees: [GitWorktree]) {
        let groups = Dictionary(grouping: worktrees, by: \.repository)
        let names = Dictionary(grouping: groups.keys) { URL(filePath: $0).lastPathComponent }
        self.all = groups
            .map { path, worktrees in
                let folder = URL(filePath: path)
                let name = folder.lastPathComponent
                let isShared = (names[name]?.count ?? 0) > 1
                return WorktreeProject(
                    path: path,
                    name: isShared ? "\(folder.deletingLastPathComponent().lastPathComponent)/\(name)" : name,
                    worktrees: worktrees,
                )
            }
            .sorted { ($1.kilobytes, $0.path) < ($0.kilobytes, $1.path) }
    }

    /// The rows as the arrow keys go through them.
    var rows: [GitWorktree] {
        self.all.flatMap(\.worktrees)
    }
}
