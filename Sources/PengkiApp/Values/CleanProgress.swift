import PengkiKit

/// How far a clean is: the item it is on, and which of how many that is.
struct CleanProgress: Equatable {
    let item: Item
    /// Counted from 1.
    let number: Int
    let count: Int
}
