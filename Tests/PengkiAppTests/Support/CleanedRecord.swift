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
}
