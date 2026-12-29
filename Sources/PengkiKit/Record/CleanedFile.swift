import Dispatch
public import Foundation
import System

/// The record of what was cleaned in the last 90 days: a file with a line of
/// JSON for each clean that took something and each one put back.
///
/// The app and the command line tool may write at the same moment, so each
/// only adds at the end. Trimming puts another file in this one's place, where
/// a line added to the old one meanwhile would be lost, so both hold a lock:
/// the folder's, since that one stays.
///
/// It waits for the lock and the disk on a queue of its own, never on the
/// main actor or on one of Swift concurrency's few threads.
public actor CleanedFile {
    public nonisolated let url: URL
    private let clock: any WallClock
    private let queue = DispatchSerialQueue(label: "\(ProductInfo.bundleIdentifier).cleaned")

    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        unsafe self.queue.asUnownedSerialExecutor()
    }

    /// `<home>/Library/Application Support/Pengki/cleaned.jsonl`, beside the
    /// last scan.
    public init(home: String, clock: any WallClock = SystemClock()) {
        self.url = ScanStore.standard(home: home).url.deletingLastPathComponent().appending(path: "cleaned.jsonl")
        self.clock = clock
    }

    /// Adds `lines` at the end, then drops what is over 90 days old.
    public func add(_ lines: [CleanedLine]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        // It starts a line of its own too, so one a full disk cut short
        // before it takes none of these with it.
        let text = try lines.reduce(into: Data("\n".utf8)) { text, line in
            try text.append(encoder.encode(line) + Data("\n".utf8))
        }
        let folder = self.url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let lock = try unsafe FileDescriptor.open(
            folder.path(percentEncoded: false),
            .readOnly,
            options: [.directory, .exclusiveLock, .closeOnExec],
        )
        try lock.closeAfter {
            let file = try unsafe FileDescriptor.open(
                self.url.path(percentEncoded: false),
                .writeOnly,
                options: [.append, .create, .closeOnExec],
                permissions: .ownerReadWrite,
            )
            _ = try file.closeAfter { try file.writeAll(text) }
            // The lines are in. A full disk may have no room to trim: the next time will do.
            try? self.trim()
        }
    }

    /// What the record says. None yet is an empty one, and one that can't be
    /// read throws.
    public func load() throws -> CleanedHistory {
        do {
            return try CleanedHistory(self.texts().map(CleanedEntry.init))
        } catch CocoaError.fileReadNoSuchFile {
            return CleanedHistory([])
        }
    }

    /// Drops what counts on a day more than 90 days ago, but for the last line
    /// that old, which says the record goes back further. A line it can't read
    /// has no date it knows, so it goes only once one added after it is that old.
    /// The lock is held.
    private func trim() throws {
        // An hour more, as the day the clocks go back has 25.
        let oldest = self.clock.now().addingTimeInterval(-(90 * 24 + 1) * 60 * 60)
        let texts = try self.texts()
        let entries = texts.map(CleanedEntry.init)
        let lastOld = entries.lastIndex { $0.line.map { $0.date < oldest } ?? false } ?? -1
        let kept = zip(texts, entries).enumerated().filter { index, entry in
            index == lastOld || entry.1.line.map { $0.counted >= oldest } ?? (index > lastOld)
        }
        guard kept.count < texts.count else {
            return
        }

        try Data(kept.flatMap { $0.element.0 + Data("\n".utf8) }).write(to: self.url, options: .atomic)
    }

    private func texts() throws -> [Data] {
        try Data(contentsOf: self.url).split(separator: UInt8(ascii: "\n"))
    }
}
