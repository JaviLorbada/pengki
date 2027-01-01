import Foundation
import PengkiKit

/// The day something was last used, as an inspector says it: "2026-07-08, 98
/// days ago". Its row says only how long ago, as `TimeAgo` does.
struct DatedUse {
    private let day: String
    private let days: Int?

    /// - Parameter days: how many days ago it was; nil when nobody knows.
    init(day: String, days: Int?) {
        self.day = day
        self.days = days
    }

    init(_ date: Date, now: Date) {
        self.init(
            day: DayFormat.utc(date),
            days: Int((now.timeIntervalSince(date) / (24 * 3600)).rounded(.down)),
        )
    }

    /// Only the day, when it was today or nobody knows how long ago.
    var text: String {
        guard let days, days > 0 else {
            return self.day
        }

        return "\(self.day), \(days == 1 ? "1 day" : "\(days) days") ago"
    }
}
