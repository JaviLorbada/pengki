import Foundation
import PengkiKit

/// A day on the Cleaned screen.
struct CleanedDay: Equatable {
    /// The moment it starts.
    let date: Date
    /// What was cleaned of each cache, which can be nothing; nil before the
    /// record began, when nobody knows.
    let caches: [CleanedGroup: CleanedSum]?
}
