import Foundation
import PengkiKit

/// The Cleaned screen's words for its days, with the day and the month in the
/// order the calendar's language has them.
struct CleanedDates {
    private let now: Date
    private let calendar: Calendar
    private let style: Date.FormatStyle

    init(now: Date, calendar: Calendar) {
        self.now = now
        self.calendar = calendar
        self.style = Date.FormatStyle(
            locale: calendar.locale ?? .current,
            calendar: calendar,
            timeZone: calendar.timeZone,
        )
    }

    /// "Today", "Sunday 27 December", "2 to 8 December" or "23 December to
    /// today": the days somebody knows of, when there are any.
    func dates(of days: [CleanedDay]) -> String {
        guard let last = days.last?.date, let oldest = days.first?.date else {
            return ""
        }
        guard let first = days.first(where: { $0.caches != nil })?.date else {
            return "\(self.span(from: oldest, to: last)), before \(ProductInfo.name) started counting"
        }

        return self.span(from: first, to: last)
    }

    /// "1 October to today, week by week", or "Since Sunday, when Pengki
    /// started counting, day by day".
    func dates(of days: [CleanedDay], since began: Date, over period: CleanedPeriod) -> String {
        let isWhole = days.allSatisfy { $0.caches != nil }
        return (isWhole ? self.dates(of: days) : self.since(began))
            + (period.daysInBar == 1 ? ", day by day" : ", week by week")
    }

    /// What is written under the bars that start on `starts`, the oldest first:
    /// under each its weekday, under Mondays the date, or under the first week
    /// that starts in a month its name.
    func labels(under starts: [Date], over period: CleanedPeriod) -> [String?] {
        switch period {
        case .week:
            return starts.map { self.isToday($0) ? "Today" : $0.formatted(self.style.weekday(.abbreviated)) }
        case .month:
            return starts.map { start in
                self.calendar.component(.weekday, from: start) == 2
                    ? start.formatted(self.style.day().month(.abbreviated))
                    : nil
            }
        case .quarter:
            let months = starts.map { self.calendar.component(.month, from: $0) }
            return starts.indices.map { index in
                // The oldest month needs room before the next one's name.
                let isFirst = index == 0
                    ? months.prefix(3).allSatisfy { $0 == months[0] }
                    : months[index] != months[index - 1]
                return isFirst ? starts[index].formatted(self.style.month(.wide)) : nil
            }
        }
    }

    private func span(from first: Date, to last: Date) -> String {
        if self.isToday(last) {
            return self.isToday(first) ? "Today" : "\(self.day(first)) to today"
        }
        guard first < last else {
            return first.formatted(self.style.weekday(.wide).day().month(.wide))
        }

        let start = self.day(first)
        let end = self.day(last)
        guard self.calendar.isDate(first, equalTo: last, toGranularity: .month) else {
            return "\(start) to \(end)"
        }

        // The month once, where a day has it. Foundation's own intervals keep
        // the language's order when the Mac's region has another.
        let month = last.formatted(self.style.month(.wide))
        return end.hasSuffix(month)
            ? "\(self.without(month, start)) to \(end)"
            : "\(start) to \(self.without(month, end))"
    }

    private func without(_ month: String, _ day: String) -> String {
        day.replacing(month, with: "").trimmingCharacters(in: .whitespaces)
    }

    /// The date once a weekday could be another week's.
    private func since(_ began: Date) -> String {
        let weekAgo = self.calendar.date(byAdding: .day, value: -6, to: self.calendar.startOfDay(for: self.now))
        let day = if self.isToday(began) {
            "today"
        } else if let weekAgo, began >= weekAgo {
            began.formatted(self.style.weekday(.wide))
        } else {
            self.day(began)
        }
        return "Since \(day), when \(ProductInfo.name) started counting"
    }

    private func day(_ date: Date) -> String {
        date.formatted(self.style.day().month(.wide))
    }

    private func isToday(_ date: Date) -> Bool {
        self.calendar.isDate(date, inSameDayAs: self.now)
    }
}
