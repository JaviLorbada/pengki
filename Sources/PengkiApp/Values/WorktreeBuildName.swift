import Foundation

/// What a build folder in a git worktree outside the project folders is
/// called: by the worktree, "fix-login", and the project's folder when that is
/// another one inside it, "fix-login/Tool".
struct WorktreeBuildName {
    let text: String

    init(folder: String, worktree: String) {
        let project = URL(fileURLWithPath: folder).deletingLastPathComponent().lastPathComponent
        self.text = worktree.split(separator: "/").last.map(String.init) == project
            ? worktree
            : "\(worktree)/\(project)"
    }
}
