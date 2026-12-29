import Foundation
import PengkiKit

/// The worktrees listed by the repository they belong to, and which of the
/// projects the list shows.
struct WorktreeProjects: Equatable {
    /// Every project, the one with the most in its worktrees first.
    let all: [WorktreeProject]
    /// The only one the list shows; nil for all of them, also when the one
    /// chosen has no worktrees left.
    let chosen: WorktreeProject?

    init(_ worktrees: [GitWorktree], chosen path: String?) {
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
        self.chosen = self.all.first { $0.path == path }
    }

    /// The sections the list shows.
    var shown: [WorktreeProject] {
        self.chosen.map { [$0] } ?? self.all
    }

    /// The rows the list shows, as the arrow keys go through them.
    var rows: [GitWorktree] {
        self.shown.flatMap(\.worktrees)
    }

    /// Whether there is more than one to choose from.
    var canChoose: Bool {
        self.all.count > 1
    }
}
