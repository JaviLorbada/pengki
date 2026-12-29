import Foundation
import PengkiKit

extension GitWorktree {
    /// A worktree of the sample portfolio repository, on a branch of the same name.
    init(
        named name: String,
        detached: Bool = false,
        changes: Int = 0,
        ignoredFiles: [String] = [],
        commitsKept: Bool = true,
        locked: Bool = false,
        mountedDisks: [String]? = [],
        archive: String? = nil,
        innerRepository: String? = nil,
        sawAll: Bool? = true,
        repository: String = "/Users/someone/Documents/Workspace/portfolio",
        kilobytes: Int64 = 623_000,
    ) {
        self.init(
            path: "\(repository)/.tool/worktrees/\(name)",
            repository: repository,
            branch: detached ? nil : name,
            kilobytes: kilobytes,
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
