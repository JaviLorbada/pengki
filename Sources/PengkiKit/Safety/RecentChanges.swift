import Darwin
import Foundation
import System

/// The changes in a build folder in the last `QuietTime`: in a worktree, a
/// coding agent may be building there right now.
///
/// A build writes in its folder as it goes, so one that runs now has changed
/// something in it lately. That can be at any depth, and a folder's
/// own date only says when something directly in it was made, renamed or
/// removed, so every entry counts. Each counts by its status change time,
/// which macOS sets as the entry is written, moved or given another date, and
/// which nothing can set back: npm, tar and rsync give the files and folders
/// they write old modification dates. It also changes when another hard link
/// to the file comes or goes, as pnpm can share its files between projects:
/// then a folder waits when it didn't need to.
struct RecentChanges: Sendable {
    /// When the search began.
    private let now: Date
    private let start: Date

    init(before now: Date) {
        self.now = now
        self.start = QuietTime().start(before: now)
    }

    /// When the change was that `entry`, from a walk through the folder,
    /// shows; nil when it shows none. One that can't be read shows none:
    /// `KeepReasons` keeps its folder for that.
    func date(of entry: FileTree.Entry) -> Date? {
        // Listed, and gone when the walk got to it.
        if entry.error == .noSuchFileOrDirectory {
            return entry.level > 0 ? self.now : nil
        }
        guard let status = entry.status else {
            return nil
        }

        // Moving the folder, as Put Back does, changes its own status and
        // nothing in it, and leaves its modification date.
        let time = entry.level == 0 ? status.st_mtimespec : status.st_ctimespec
        let date = Date(timeIntervalSince1970: TimeInterval(time.tv_sec) + TimeInterval(time.tv_nsec) / 1_000_000_000)
        return date >= self.start ? date : nil
    }
}
