import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The Cleaned screen's dates")
struct CleanedDatesTests {
    private let record: CleanedRecord
    private let dates: CleanedDates

    init() throws {
        self.record = try CleanedRecord()
        self.dates = CleanedDates(now: self.record.now, calendar: self.record.calendar)
    }

    /// The days from `oldest` days ago to `newest`, with nothing cleaned, or
    /// none known of.
    private func days(_ oldest: Int, to newest: Int = 0, areKnown: Bool = true) throws -> [CleanedDay] {
        try (newest...oldest).reversed().map { ago in
            try CleanedDay(date: self.record.ago(ago, hour: 0), caches: areKnown ? [:] : nil)
        }
    }

    @Test
    func `a bar says its day or its days, today by its name`() throws {
        let bars = try [
            self.days(2, to: 2),
            self.days(0),
            self.days(34, to: 28),
            self.days(27, to: 21),
            self.days(6),
        ]
        #expect(bars.map(self.dates.dates(of:)) == [
            "Sunday 27 December",
            "Today",
            "25 November to 1 December",
            "2 to 8 December",
            "23 December to today",
        ])
    }

    /// The last one is a Mac in American English, with Spain as its region.
    @Test(arguments: [
        ("en_US", ["December 2 to 8", "November 25 to December 1", "December 23 to today"]),
        ("en_DE", ["2. to 8. December", "25. November to 1. December", "23. December to today"]),
        ("en_US@rg=eszzzz", ["2 to 8 December", "25 November to 1 December", "23 December to today"]),
    ])
    func `the day and the month are in the region's order, whatever the language`(
        locale: String,
        texts: [String],
    ) throws {
        let record = try CleanedRecord(locale: locale)
        let dates = CleanedDates(now: record.now, calendar: record.calendar)
        let bars = try [self.days(27, to: 21), self.days(34, to: 28), self.days(6)]
        #expect(bars.map(dates.dates(of:)) == texts)
    }

    @Test
    func `7 days name each day, 30 days date the Mondays, and 90 days name the months`() throws {
        // The oldest of 90 days' weeks has 6.
        let starts: [(CleanedPeriod, [Int])] = [
            (.week, Array(0...6)),
            (.month, Array(0...29)),
            (.quarter, Array(stride(from: 6, through: 83, by: 7)) + [89]),
        ]
        let labels = try starts.map { period, ago in
            let days = try ago.reversed().map { try self.record.ago($0, hour: 0) }
            return self.dates.labels(under: days, over: period).enumerated().compactMap { index, label in
                label.map { "\(index) \($0)" }
            }
        }
        #expect(labels == [
            ["0 Wed", "1 Thu", "2 Fri", "3 Sat", "4 Sun", "5 Mon", "6 Today"],
            ["0 30 Nov", "7 7 Dec", "14 14 Dec", "21 21 Dec", "28 28 Dec"],
            ["0 October", "5 November", "9 December"],
        ])
    }

    @Test
    func `the oldest month goes unnamed when the next name would run into it`() throws {
        let starts = try [75, 68, 61, 54, 47].map { try self.record.ago($0) }
        #expect(self.dates.labels(under: starts, over: .quarter) == ["October", nil, nil, "November", nil])
        let later = Array(starts.dropFirst())
        #expect(self.dates.labels(under: later, over: .quarter) == [nil, nil, "November", nil])
    }

    @Test
    func `counting that started within the week says the weekday, before it the date, and today says so`() throws {
        let days = try self.days(29, areKnown: false)
        let since = try [0, 6, 7].map { ago in
            try self.dates.dates(of: days, since: self.record.ago(ago), over: .month)
        }
        #expect(since == [
            "Since today, when Pengki started counting, day by day",
            "Since Wednesday, when Pengki started counting, day by day",
            "Since 22 December, when Pengki started counting, day by day",
        ])
    }
}
