/// One kind of thing a coding agent or AI tool keeps, in one folder or
/// several, and its size.
public struct AgentPart: Sendable, Codable, Equatable, Identifiable {
    public enum Kind: String, Sendable, Codable, CaseIterable {
        /// Past sessions: their transcripts and the files they changed.
        case history
        /// What the tool downloads or works out again when it needs it.
        case caches
        /// The disk images of the virtual machine the tool works in.
        case sandboxImages
    }

    public let kind: Kind
    /// The folders it counts, each resolved through the path policy.
    public let paths: [String]
    public let kilobytes: Int64

    public var id: Kind {
        self.kind
    }

    public init(kind: Kind, paths: [String], kilobytes: Int64) {
        self.kind = kind
        self.paths = paths
        self.kilobytes = kilobytes
    }
}
