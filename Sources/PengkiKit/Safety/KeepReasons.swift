import Foundation
import System

/// What a walk through a build folder found that keeps it.
struct KeepReasons: Sendable {
    /// The first git repository that counts.
    private(set) var repository: String?
    /// Every Xcode archive, as far as the walk got.
    private(set) var archives: [String] = []
    /// The newest change the search looks for, as far as the walk got.
    private(set) var newestChange: Date?
    /// Whether something in the folder couldn't be read.
    private var hasUnread = false
    /// Whether the walk came back to the folder itself, which it leaves last,
    /// unless it couldn't start or broke off.
    private var isFinished = false

    var hasChanged: Bool {
        self.newestChange != nil
    }

    var isEmpty: Bool {
        self.repository == nil && self.archives.isEmpty && !self.hasChanged && !self.hasUnread
    }

    /// Whether the walk looked all through the folder: only then does finding
    /// nothing mean that nothing is there.
    var sawAll: Bool {
        self.isFinished && !self.hasUnread
    }

    /// Notes what `search` makes of an entry in `folder`, and says whether it
    /// is the first change or repository, or an archive.
    mutating func note(_ entry: FileTree.Entry, in folder: String, search: RepositorySearch) -> Bool {
        if entry.level == 0, entry.kind != .directory {
            self.isFinished = true
        }
        // One already gone is nothing to keep.
        if entry.kind == .unreadable || entry.kind == .error, entry.error != .noSuchFileOrDirectory {
            self.hasUnread = true
        }
        let hadChanged = self.hasChanged
        if let change = search.recentChanges?.date(of: entry) {
            self.newestChange = max(self.newestChange ?? change, change)
        }
        if self.repository == nil, let found = search.repository(at: entry, in: folder) {
            self.repository = found
            return true
        }
        if let found = search.archive(at: entry, in: folder) {
            self.archives.append(found)
            return true
        }
        return self.hasChanged != hadChanged
    }
}
