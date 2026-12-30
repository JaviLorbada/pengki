public import Foundation

/// A build folder in a worktree in which something changed too recently: a
/// build may be running in it. It isn't among its item's `paths` and counts in
/// no size, so cleaning the item never takes it. Only cleaning it as a part of
/// the item, picked by itself, does.
public struct UncountedFolder: Sendable, Equatable, Codable {
    /// The folder, resolved.
    public let path: String
    /// Its size, as `du -sk` prints it.
    public let kilobytes: Int64
    /// When something in it last changed, as the scan saw it.
    public let lastChange: Date
    /// The first git repository in it, which goes with it; nil when it has none.
    public let repository: String?

    public init(path: String, kilobytes: Int64, lastChange: Date, repository: String? = nil) {
        self.path = path
        self.kilobytes = kilobytes
        self.lastChange = lastChange
        self.repository = repository
    }

    /// The same as a folder kept for its repository; nil when it has none.
    var kept: KeptFolder? {
        self.repository.map { KeptFolder(path: self.path, repository: $0, kilobytes: self.kilobytes) }
    }
}
