import Foundation
import PengkiKit
@testable import PengkiApp

/// SwiftPM's build folders as a scan finds them while a coding agent works:
/// one in a project, which counts, and one in the worktree `fix-login`, which
/// changed 20 minutes ago.
struct RecentBuilds {
    let now = Date(timeIntervalSince1970: 1_793_000_000)
    let settled = "/Users/someone/Developer/Atlas/.build"
    let recent = "/Users/someone/.agent/worktrees/fix-login/.build"

    var lastChange: Date {
        self.now.addingTimeInterval(-20 * 60)
    }

    /// "20 minutes ago".
    var ago: String {
        StatusText.relative(self.lastChange, to: self.now)
    }

    /// The item with the folder that counts, unless it takes nothing.
    /// `repository` is one in the other.
    func result(settled: Int64 = 3072, recent: Int64 = 1024, repository: String? = nil) -> ItemResult {
        let paths = settled > 0 ? [self.settled] : []
        let used = self.now.addingTimeInterval(-3 * 24 * 3600)
        return ItemResult(
            item: .swiftpmBuilds,
            paths: paths,
            kilobytes: settled,
            location: "",
            folderKilobytes: settled > 0 ? [self.settled: settled] : [:],
            kept: [],
            worktrees: [self.recent: "fix-login"],
            uncounted: [UncountedFolder(
                path: self.recent,
                kilobytes: recent,
                lastChange: self.lastChange,
                repository: repository,
            )],
            lastModified: settled > 0 ? used : nil,
            folderLastModified: settled > 0 ? [self.settled: used] : [:],
        )
    }

    func row(settled: Int64 = 3072) -> ScanRow {
        ScanRow(item: .swiftpmBuilds, state: .measured, result: self.result(settled: settled))
    }
}
