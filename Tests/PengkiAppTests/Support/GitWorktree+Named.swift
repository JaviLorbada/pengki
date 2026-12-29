import Foundation
import PengkiKit

extension GitWorktree {
    /// A worktree of the sample portfolio repository, with a long branch name.
    init(
        named name: String,
        branch: String? = "javi/feature-with-a-long-branch-name",
        changes: Int = 0,
        ignoredFiles: [String] = [],
        commitsKept: Bool = true,
        locked: Bool = false,
        mountedDisks: [String]? = [],
        archive: String? = nil,
        innerRepository: String? = nil,
        sawAll: Bool? = true,
    ) {
        self.init(
            path: "/Users/someone/Documents/Workspace/portfolio/.tool/worktrees/\(name)",
            repository: "/Users/someone/Documents/Workspace/portfolio",
            branch: branch,
            kilobytes: 623_000,
            lastCommit: Date(timeIntervalSince1970: 1_792_000_000),
            changes: changes,
            ignoredFiles: ignoredFiles,
            commitsKept: commitsKept,
            isLocked: locked,
            mountedDisks: mountedDisks,
            archive: archive,
            innerRepository: innerRepository,
            sawAll: sawAll,
        )
    }
}
