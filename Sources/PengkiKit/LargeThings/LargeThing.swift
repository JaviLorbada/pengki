public import Foundation

/// Something big on the Mac that none of Pengki's items or listings has: a
/// file, an app, a library or a folder.
public struct LargeThing: Sendable, Hashable, Identifiable {
    public let path: String
    public let kind: LargeThingKind
    /// What it takes on the disk, without what `leavesOut` says.
    public let kilobytes: Int64
    /// Whether its size leaves something in it out: a folder another part of
    /// Pengki lists, or one it couldn't look in.
    public let leavesOut: Bool
    /// The newest change in it.
    public let lastModified: Date?

    public var id: String {
        self.path
    }

    public init(
        path: String,
        kind: LargeThingKind,
        kilobytes: Int64,
        leavesOut: Bool = false,
        lastModified: Date? = nil,
    ) {
        self.path = path
        self.kind = kind
        self.kilobytes = kilobytes
        self.leavesOut = leavesOut
        self.lastModified = lastModified
    }
}
