import Darwin
import Dispatch
public import Foundation
import Synchronization

/// What `du -sk` would print for one path, and whether every part of it could be read.
public struct Measurement: Sendable, Equatable {
    public var kilobytes: Int64
    /// False when the folder itself could not be read, for example because macOS
    /// denied access to another app's container. The size is then unknown, not zero.
    public var readable: Bool
    /// The first git repository a `RepositorySearch` found: the folder is
    /// kept, so its size is its own and not the item's.
    public var repository: String?
    /// Every Xcode archive it found, which keep the folder too.
    public let archives: [String]
    /// False when it searched but couldn't look all through the folder, which
    /// keeps the folder too.
    public let searchedAll: Bool
    /// When something in it last changed, if that is so recent that a build
    /// may be running in it, in whole seconds as a saved scan keeps it.
    public let recentChange: Date?
    /// When anything in the folder, the folder and its folders included,
    /// last changed: the newest modification time, in whole seconds as a
    /// saved scan keeps it. Nil when nothing in it could be read.
    public let lastModified: Date?

    public init(
        kilobytes: Int64,
        readable: Bool = true,
        repository: String? = nil,
        archives: [String] = [],
        searchedAll: Bool = true,
        recentChange: Date? = nil,
        lastModified: Date? = nil,
    ) {
        self.kilobytes = kilobytes
        self.readable = readable
        self.repository = repository
        self.archives = archives
        self.searchedAll = searchedAll
        self.recentChange = recentChange
        self.lastModified = lastModified
    }

    /// Whether what the search found keeps the folder out of the item's size.
    var isKept: Bool {
        self.repository != nil || !self.archives.isEmpty || !self.searchedAll || self.recentChange != nil
    }
}

/// Measures folders the way `du -sk` does: allocated 512-byte blocks of every
/// entry, files with several hard links counted once, symlinks never followed.
///
/// The bash script took its sizes from `du`, and the report has to print the
/// same numbers, so this counts `st_blocks` like `du` rather than asking for
/// `totalFileAllocatedSizeKey`, which counts hard links once per name.
public struct SizeMeasurer: Sendable {
    /// How many entries pass between progress reports.
    public var progressInterval: Int
    private let signposts = Signposts()

    public init(progressInterval: Int = 2000) {
        self.progressInterval = progressInterval
    }

    /// Measures one path. `progress` receives the running total in bytes.
    public func measure(_ path: String, progress: ((Int64) -> Void)? = nil) -> Measurement {
        self.measure(path, search: nil, progress: progress)
    }

    /// Measures one path, naming the first git repository and every Xcode
    /// archive `search` finds in it. Progress counts nothing of a folder from then on.
    func measure(_ path: String, search: RepositorySearch?, progress: ((Int64) -> Void)?) -> Measurement {
        self.measure(path, search: search, shouldStop: { Task.isCancelled }, progress: progress)
    }

    /// Measures one path on a GCD thread, so a long walk doesn't hold one of
    /// the few threads Swift concurrency runs tasks on, at the calling task's
    /// priority. Cancelling the task stops the walk at its next progress
    /// report.
    public func measureOffPool(_ path: String, progress: (@Sendable (Int64) -> Void)? = nil) async -> Measurement {
        await self.measureOffPool(path, search: nil, progress: progress)
    }

    /// `measureOffPool`, naming what `search` finds.
    func measureOffPool(
        _ path: String,
        search: RepositorySearch?,
        progress: (@Sendable (Int64) -> Void)?,
    ) async -> Measurement {
        let stop = Mutex(false)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: WorkQuality().dispatch).async {
                    continuation.resume(returning: self.measure(
                        path,
                        search: search,
                        shouldStop: { stop.withLock { $0 } },
                        progress: progress,
                    ))
                }
            }
        } onCancel: {
            stop.withLock { $0 = true }
        }
    }

    func measure(
        _ path: String,
        search: RepositorySearch? = nil,
        shouldStop: () -> Bool,
        progress: ((Int64) -> Void)?,
    ) -> Measurement {
        let interval = self.signposts.folder(path)
        var blocks: Int64 = 0
        var hardLinks = HardLinks()
        var visited = 0
        var readable = true
        var reasons = KeepReasons()
        var stopped = false
        var newest: Int?

        FileTree().walk(path) { entry in
            if let search, reasons.note(entry, in: path, search: search) {
                progress?(0)
            }
            visited += 1
            if visited.isMultiple(of: self.progressInterval) {
                if shouldStop() {
                    stopped = true
                    return .stop
                }
                if reasons.isEmpty {
                    progress?((blocks + 1) / 2 * 1024)
                }
            }
            // A directory comes twice, before and after its children.
            if entry.kind != .directory, let status = entry.status {
                newest = max(newest ?? .min, status.st_mtimespec.tv_sec)
            }
            switch entry.kind {
            case .directory:
                return .proceed
            case .directoryPost:
                blocks += Int64(entry.status?.st_blocks ?? 0)
            case .unreadable,
                 .error:
                if entry.level == 0 {
                    readable = false
                }
            case .other:
                guard let status = entry.status else {
                    break
                }

                blocks += hardLinks.blocks(of: status)
            }
            return .proceed
        }

        let kilobytes = (blocks + 1) / 2
        interval.end(kilobytes: kilobytes)
        let measurement = Measurement(
            kilobytes: kilobytes,
            readable: readable,
            repository: reasons.repository,
            archives: reasons.archives,
            // A cancelled walk says nothing of the folder.
            searchedAll: search == nil || stopped || reasons.sawAll,
            recentChange: reasons.newestChange.map {
                Date(timeIntervalSince1970: $0.timeIntervalSince1970.rounded(.down))
            },
            lastModified: newest.map { Date(timeIntervalSince1970: TimeInterval($0)) },
        )
        progress?(measurement.isKept ? 0 : kilobytes * 1024)
        return measurement
    }

    /// The files with more than one hard link met so far, so each counts
    /// its blocks once.
    private struct HardLinks {
        private var seen = Set<FileID>()

        /// A file's blocks, or none when another of its hard links counted them.
        mutating func blocks(of status: stat) -> Int64 {
            if status.st_nlink > 1, !self.seen.insert(FileID(status)).inserted {
                return 0
            }
            return Int64(status.st_blocks)
        }
    }
}
