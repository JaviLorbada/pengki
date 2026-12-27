import Foundation
@testable import PengkiApp

/// What a Canvas drew of a clean's bites: how often, and what it showed.
/// Not observed, or noting it would draw again.
@MainActor
final class DrawnBites {
    /// How many times it drew.
    private(set) var count = 0
    /// The bites that were in, the last time.
    private(set) var bitesIn = 0
    /// Whether it ever drew one while it moved.
    private(set) var showedMoving = false

    func add(_ chews: BiteChews, at now: TimeInterval) {
        self.count += 1
        self.bitesIn = chews.done(at: now)
        self.showedMoving = self.showedMoving || chews.isMoving(at: now)
    }
}
