/// A folder in a custom DerivedData location that Xcode didn't clearly
/// make, most often someone's own project. It isn't among its item's `paths`
/// and counts in no size, so cleaning the item, or any part of it, never
/// takes it. Only `Engine.clean(_:of:)` does, one folder at a time.
public struct UnrecognizedFolder: Sendable, Equatable, Codable {
    /// The folder, resolved.
    public let path: String
    /// Whether it is a git repository.
    public let isRepository: Bool
    /// Why Pengki never cleans it, even picked by itself; nil when it can go,
    /// and in scans saved before.
    public let protection: FolderProtection?

    public init(path: String, isRepository: Bool, protection: FolderProtection? = nil) {
        self.path = path
        self.isRepository = isRepository
        self.protection = protection
    }
}
