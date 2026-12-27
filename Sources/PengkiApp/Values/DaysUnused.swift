import Foundation

/// How long something has gone unused, in the words its flag says on every
/// screen: "144 days unused". Where a change is all its date says, it claims
/// no more: "144 days unchanged".
struct DaysUnused {
    private let days: Int
    private let isUse: Bool

    init(_ days: Int, isUse: Bool = true) {
        self.days = days
        self.isUse = isUse
    }

    /// The whole days from its last use to `now`; nil before `staleDays` of
    /// them, or when nobody knows when that was.
    init?(since lastUse: Date?, now: Date, atLeast staleDays: Int) {
        let days = lastUse.map { Int((now.timeIntervalSince($0) / (24 * 3600)).rounded(.down)) }
        guard let days, days >= staleDays else {
            return nil
        }

        self.init(days)
    }

    var text: String {
        "\(self.days == 1 ? "1 day" : "\(self.days) days") \(self.isUse ? "unused" : "unchanged")"
    }
}
