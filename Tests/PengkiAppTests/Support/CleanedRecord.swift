import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Lines for the record of what was cleaned, written on days before 29
/// December 2026, a Tuesday, at a quarter past nine in the evening in Madrid.
struct CleanedRecord {
    let calendar: Calendar
    let now: Date

    init(locale: String = "en_GB") throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        calendar.locale = Locale(identifier: locale)
        self.calendar = calendar
        self.now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 12,
            day: 29,
            hour: 21,
            minute: 15,
        )))
    }

    func ago(_ days: Int, hour: Int = 12) throws -> Date {
        let day = try #require(self.calendar.date(byAdding: .day, value: -days, to: self.now))
        return try #require(self.calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day))
    }

    func clean(
        _ date: Date,
        _ megabytes: Int64?,
        of item: Item? = .npmCache,
        atLeast: Bool = false,
        to: CleanedLine.Destination = .trash,
    ) -> CleanedLine {
        CleanedLine(
            date: date,
            item: item,
            kilobytes: megabytes.map { $0 * 1000 },
            atLeast: atLeast || megabytes == nil,
            to: to,
            by: .app,
        )
    }

    func putBack(_ clean: CleanedLine, on date: Date) -> CleanedLine {
        CleanedLine(
            date: date,
            putBack: clean.date,
            item: clean.item,
            kilobytes: clean.kilobytes,
            atLeast: clean.atLeast,
            to: .trash,
            by: .app,
        )
    }

    func summary(
        _ lines: [CleanedLine],
        broken: Int = 0,
        newer: Int = 0,
        unwritten: Int = 0,
        over period: CleanedPeriod = .week,
    ) -> CleanedSummary {
        CleanedSummary(
            CleanedHistory(lines: lines, broken: broken, newer: newer),
            unwritten: unwritten,
            over: period,
            now: self.now,
            calendar: self.calendar,
        )
    }
}
