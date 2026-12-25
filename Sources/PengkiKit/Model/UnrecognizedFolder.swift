/// A folder in a custom DerivedData location that Xcode didn't clearly
/// make, most often someone's own project. It is only listed: it isn't among
/// its item's `paths` and counts in no size, so cleaning the item, or any
/// part of it, never takes it.
public struct UnrecognizedFolder: Sendable, Equatable, Codable {
    /// The folder, resolved.
    public let path: String
    /// Whether it is a git repository.
    public let isRepository: Bool

    public init(path: String, isRepository: Bool) {
        self.path = path
        self.isRepository = isRepository
    }
}
