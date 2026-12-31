/// A folder a search for what is big has no size for.
public struct MissedFolder: Sendable, Hashable {
    public enum Reason: Sendable {
        /// Looking in it makes macOS ask for permission, so Pengki didn't.
        case wouldAsk
        /// macOS, or the folder's own permissions, didn't allow it.
        case refused
    }

    public let path: String
    public let reason: Reason

    public init(path: String, reason: Reason) {
        self.path = path
        self.reason = reason
    }
}
