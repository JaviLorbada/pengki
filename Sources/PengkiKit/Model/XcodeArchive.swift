import Darwin
public import Foundation

/// An Xcode archive in a build folder: it can be the only copy of a build that
/// shipped and of its symbols, and no build makes it again.
public struct XcodeArchive: Sendable, Equatable, Codable {
    public let path: String
    /// When Xcode made it, as the archive itself says; nil when it doesn't.
    public let created: Date?
    /// The folder's number on its disk, which another one put at `path` doesn't
    /// have: the date can't tell them apart when neither has one. Nil when the
    /// folder couldn't be looked at.
    private let number: UInt64?
    /// When the folder was made, in seconds: some disks give a number again.
    private let born: Int?

    /// One nobody looked at on a disk, so a clean never takes it for the one there.
    public init(path: String, created: Date?) {
        self.path = path
        self.created = created
        self.number = nil
        self.born = nil
    }

    /// "App.xcarchive", as Finder has it.
    public var name: String {
        FileSystem.basename(self.path)
    }

    /// The one at `path`, as it is now.
    init(at path: String) {
        var status = stat()
        let isThere = unsafe lstat(path, &status) == 0
        self.path = path
        self.created = PropertyList.dictionary(at: "\(path)/Info.plist")?["CreationDate"] as? Date
        self.number = isThere ? status.st_ino : nil
        self.born = isThere ? status.st_birthtimespec.tv_sec : nil
    }

    /// Whether this is surely one of those a scan `named`, not another that got
    /// to the same path since.
    func isOne(of named: [XcodeArchive]) -> Bool {
        self.number != nil && named.contains(self)
    }
}
