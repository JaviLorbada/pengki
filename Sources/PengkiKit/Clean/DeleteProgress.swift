/// How far deleting an item, or parts of it, has got.
public struct DeleteProgress: Sendable, Equatable {
    /// The bytes gone of all that goes.
    public let removedBytes: Int64
    /// Those of them the item's size had: not of a folder that isn't counted.
    public let countedBytes: Int64

    public init(removedBytes: Int64 = 0, countedBytes: Int64 = 0) {
        self.removedBytes = removedBytes
        self.countedBytes = countedBytes
    }

    /// This and `bytes` more, which the item's size had when `counted`.
    func adding(_ bytes: Int64, counted: Bool) -> DeleteProgress {
        DeleteProgress(
            removedBytes: self.removedBytes + bytes,
            countedBytes: self.countedBytes + (counted ? bytes : 0),
        )
    }
}
