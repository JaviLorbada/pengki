import Foundation
import Synchronization
import System
@testable import PengkiKit

/// The disk as it is, except that removing a path in `failing` throws its
/// errno the first `times` tries, as when something holds it up for a
/// moment. What `losing` names in such a folder goes before the error, as when
/// a delete stops halfway. Every try is written down. A folder in `unlisted`
/// can't be listed, whatever its permissions say, as when the app has too many
/// files open. Of one in `cutShort`, only the names given for it can be read.
final class FlakyFileSystem: FileSystemAccess {
    let tries = Mutex<[String]>([])
    private let failing: [String: Errno]
    private let losing: [String: String]
    private let times: Int
    private let unlisted: Set<String>
    private let cutShort: [String: [String]]
    private let disk = LiveFileSystem()

    init(
        failing: [String: Errno] = [:],
        losing: [String: String] = [:],
        times: Int = 1,
        unlisted: Set<String> = [],
        cutShort: [String: [String]] = [:],
    ) {
        self.failing = failing
        self.losing = losing
        self.times = times
        self.unlisted = unlisted
        self.cutShort = cutShort
    }

    func listing(_ directory: String) -> FolderListing {
        if let names = self.unlisted.contains(directory) ? [] : self.cutShort[directory] {
            return FolderListing(names: names, isWhole: false)
        }
        return self.disk.listing(directory)
    }

    func isDirectory(_ path: String) -> Bool {
        self.disk.isDirectory(path)
    }

    func isSymlink(_ path: String) -> Bool {
        self.disk.isSymlink(path)
    }

    func exists(_ path: String) -> Bool {
        self.disk.exists(path)
    }

    func modificationTime(_ path: String) -> Int {
        self.disk.modificationTime(path)
    }

    func birthTime(_ path: String) -> Int {
        self.disk.birthTime(path)
    }

    func contents(of path: String) -> Data? {
        self.disk.contents(of: path)
    }

    func remove(_ path: String, progress: @escaping @Sendable (Int64?) -> Void) throws {
        let tried = self.tries.withLock {
            $0.append(path)
            return $0.count { $0 == path }
        }
        if let error = self.failing[path], tried <= self.times {
            if let name = self.losing[path] {
                try self.disk.remove("\(path)/\(name)", progress: progress)
            }
            throw error
        }

        try self.disk.remove(path, progress: progress)
    }
}
