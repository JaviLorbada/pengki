public import Foundation

/// An Xcode archive in a build folder: it can be the only copy of a build that
/// shipped and of its symbols, and no build makes it again.
public struct XcodeArchive: Sendable, Equatable, Codable {
    public let path: String
    /// When Xcode made it, as the archive itself says; nil when it doesn't.
    public let created: Date?

    public init(path: String, created: Date?) {
        self.path = path
        self.created = created
    }

    /// The one at `path`, as it is now.
    init(at path: String) {
        let info = PropertyList.dictionary(at: "\(path)/Info.plist")
        self.init(path: path, created: info?["CreationDate"] as? Date)
    }
}
