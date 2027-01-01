import Foundation

/// When something happened, as the Overview says it: "yesterday", "4 months
/// ago". For a list that mixes what several screens show, so that every row
/// says it the same way.
struct TimeAgo {
    let now: Date

    func text(_ date: Date) -> String {
        StatusText.relative(min(date, self.now), to: self.now)
    }

    /// Of a day such as "2026-07-08", in UTC, which says no time: "today" at
    /// its most recent. Any other text stays as it is.
    func text(day: String) -> String {
        guard let date = try? Date(day, strategy: .iso8601.year().month().day()) else {
            return day
        }

        return self.now.timeIntervalSince(date) < 24 * 3600 ? "today" : self.text(date)
    }
}
