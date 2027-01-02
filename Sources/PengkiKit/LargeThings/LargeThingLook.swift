import Darwin
import Synchronization
import System

/// Looks all through one big thing, in one walk, for what would go with it.
struct LargeThingLook: Sendable {
    /// Doesn't download what only iCloud has: that part counts as not seen.
    var walker: any FolderWalking = LocalTree()

    private struct Seen {
        var blocks: Int64 = 0
        var hardLinks = HardLinks()
        var repositories: [String] = []
        var archives: [String] = []
        var disk: FileID?
        var holdsOtherDisk = false
        var hasUnread = false
        var isFinished = false
    }

    /// What is in `path`, and whether another disk is mounted in it; nil when
    /// the task was cancelled.
    func look(through path: String) async -> (contents: LargeThingContents, holdsOtherDisk: Bool)? {
        let search = RepositorySearch()
        let packages = PackageClones(folder: path)
        let seen = Mutex(Seen())
        let walk = DetachedWalk(path)
        walk.start(with: self.walker) { entry in
            // A folder comes again after its children.
            let repository = entry.kind == .directoryPost ? nil : search.anyRepository(at: entry, besides: packages)
            let archive = search.archive(at: entry, in: path)
            seen.withLock { seen in
                seen.repositories += repository.map { [$0] } ?? []
                // One inside another is part of it.
                if let archive, seen.archives.last.map({ archive.hasBytePrefix("\($0)/") }) != true {
                    seen.archives.append(archive)
                }
                self.note(entry, in: &seen)
            }
            return .proceed
        }
        _ = await walk.wait(within: nil)
        guard !Task.isCancelled else {
            return nil
        }

        return seen.withLock { (self.contents(of: path, $0), $0.holdsOtherDisk) }
    }

    private func note(_ entry: FileTree.Entry, in seen: inout Seen) {
        // The thing itself comes last, unless the walk couldn't start or broke off.
        if entry.level == 0, ![.directory, .unreadable, .error].contains(entry.kind) {
            seen.isFinished = true
        }
        // One already gone doesn't go.
        if entry.kind == .unreadable || entry.kind == .error, entry.error != .noSuchFileOrDirectory {
            seen.hasUnread = true
        }
        guard let status = entry.status else {
            return
        }

        let id = FileID(status)
        let disk = seen.disk ?? id
        seen.disk = disk
        if !id.isOnSameDisk(as: disk) {
            seen.holdsOtherDisk = true
        } else if entry.kind != .directory {
            seen.blocks += entry.kind == .other ? seen.hardLinks.blocks(of: status) : Int64(status.st_blocks)
        }
    }

    private func contents(of path: String, _ seen: Seen) -> LargeThingContents {
        // A walk gives a folder it can't read twice, such as a `.git`.
        let below = { (paths: [String]) in
            paths
                .filter { $0.hasBytePrefix("\(path)/") }
                .map { $0.removingPrefix("\(path)/") }
                .sortedUniqueBytewise()
        }
        return LargeThingContents(
            kilobytes: (seen.blocks + 1) / 2,
            isRepository: seen.repositories.contains { $0.bytesEqual(path) },
            repositories: below(seen.repositories),
            isArchive: path.lowercased().split(separator: "/").contains { $0.hasSuffix(".xcarchive") },
            archives: below(seen.archives),
            isComplete: seen.isFinished && !seen.hasUnread,
        )
    }
}
