import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("What was cleaned in the last days")
struct CleanedSummaryTests {
    private let record: CleanedRecord

    init() throws {
        self.record = try CleanedRecord()
    }

    @Test
    func `a period is whole days with today last, and its number is what its bars add up to`() throws {
        let lines = try [
            self.record.clean(self.record.ago(89, hour: 0), 1),
            self.record.clean(self.record.ago(29, hour: 0), 20),
            self.record.clean(self.record.ago(7, hour: 23), 300),
            self.record.clean(self.record.ago(6, hour: 0), 4000),
            self.record.clean(self.record.ago(6, hour: 23), 50000),
            self.record.clean(self.record.ago(0, hour: 21), 600_000),
        ]
        for (period, bars, megabytes) in [(CleanedPeriod.week, 7, 654_000), (.month, 30, 654_320), (
            .quarter,
            13,
            654_321,
        )] {
            let summary = self.record.summary(lines, over: period)
            #expect(summary.bars.count == bars)
            #expect(summary.bars.flatMap(\.days) == summary.whole.days && summary.whole.days.count == period.days)
            #expect(try summary.whole.days.last?.date == self.record.ago(0, hour: 0))
            #expect(summary.whole.sum?.kilobytes == Int64(megabytes) * 1000)
            #expect(summary.bars.compactMap(\.sum?.kilobytes).reduce(0, +) == Int64(megabytes) * 1000)
        }
        let week = self.record.summary(lines)
        #expect(week.bars.map(\.sum?.cleans) == [2, 0, 0, 0, 0, 0, 1])
        #expect(week.figures().number == "669.7 GB")
        #expect(week.figures().notes.isEmpty)
        #expect(self.record.summary(lines, over: .quarter).bars.map(\.days.count) == [6] + Array(
            repeating: 7,
            count: 12,
        ))
    }

    @Test
    func `days before the record began are unknown, not days with nothing cleaned`() throws {
        let summary = try self.record.summary([self.record.clean(self.record.ago(2), 100)])
        #expect(summary.bars.map { $0.sum == nil } == [true, true, true, true, false, false, false])
        #expect(summary.figures().dates == "Since Sunday, when Pengki started counting, day by day")
        let before = summary.figures(of: summary.bars[0])
        #expect(before.number == "Unknown" && before.isNothing)
        #expect(before.dates == "Wednesday 23 December, before Pengki started counting")
        #expect(summary.figures(of: summary.bars[5]).number == "Nothing")

        let lines = try [self.record.clean(self.record.ago(120), 100), self.record.clean(self.record.ago(2), 100)]
        let older = self.record.summary(lines, over: .quarter)
        #expect(older.bars.allSatisfy { $0.sum != nil })
        #expect(older.figures().number == "102 MB", "what is older only says how far back the record goes")
        #expect(older.figures().dates == "1 October to today, week by week")
    }

    @Test
    func `a bar pointed at has its own number, dates and caches, and each cache keeps its place`() throws {
        let summary = try self.record.summary([
            self.record.clean(self.record.ago(1), 2000, of: .npmCache),
            self.record.clean(self.record.ago(1), 5000, of: .derivedData),
            self.record.clean(self.record.ago(1), 1000, of: .simulators),
            self.record.clean(self.record.ago(0), 4000, of: .homebrew),
            self.record.clean(self.record.ago(0), nil, of: .npmCache),
        ])
        #expect(summary.figures().caches == [
            CleanedCache(group: .cache(.xcode), size: "6.1 GB"),
            CleanedCache(group: .cache(.homebrew), size: "4.1 GB"),
            CleanedCache(group: .cache(.npm), size: "At least 2.0 GB"),
        ])
        let yesterday = summary.figures(of: summary.bars[5])
        #expect(yesterday.number == "8.2 GB" && yesterday.dates == "Monday 28 December")
        #expect(yesterday.caches.map(\.size) == ["6.1 GB", nil, "2.0 GB"])
        #expect(yesterday.spoken == "8.2 GB, Xcode 6.1 GB, npm 2.0 GB")
        let today = summary.figures(of: summary.bars[6])
        #expect(today.number == "At least 4.1 GB" && today.dates == "Today")
        #expect(today.caches.map(\.size) == [nil, "4.1 GB", "Unknown"])
        #expect(today.notes == ["For 1 of 2 cleans, Pengki couldn't tell all that went."])
    }

    @Test
    func `a big thing in no cache has a group of its own, last in the chart and its legend`() throws {
        let trip = try self.record.clean(self.record.ago(0), 9000, of: nil)
        let caches = try [
            self.record.clean(self.record.ago(0), 1000),
            self.record.clean(self.record.ago(0), 10, of: .toolCaches),
        ]
        let summary = self.record.summary(caches + [trip])
        #expect(summary.figures().caches.map(\.group.name) == ["npm", "Other tools", "Other big things"])
        #expect(summary.figures().spoken.hasSuffix("Other big things 9.2 GB"))
        #expect(CleanedChartLayout(summary.bars).pieces.last?.group == .largeThings)

        let back = try self.record.summary([trip, self.record.putBack(trip, on: self.record.ago(0))])
        #expect(back.figures().number == "Nothing")
    }

    @Test
    func `a Put Back comes off the day of its clean, and the screen says how much`() throws {
        let first = try self.record.clean(self.record.ago(10), 500)
        let second = try self.record.clean(self.record.ago(3), 200)
        let lines = try [
            first,
            second,
            self.record.putBack(first, on: self.record.ago(1)),
            self.record.putBack(second, on: self.record.ago(0)),
        ]
        let week = self.record.summary(lines)
        #expect(week.bars.allSatisfy { $0.sum?.kilobytes == 0 })
        #expect(week.figures().number == "Nothing" && week.figures().isNothing, "all of it is back")
        #expect(week.figures().caches.isEmpty)
        #expect(week.figures().notes == ["205 MB you put back isn't counted."])
        #expect(self.record.summary(lines, over: .month).figures().notes == ["717 MB you put back isn't counted."])
    }

    @Test
    func `some may be in the Trash while a clean put it there, or nobody can tell`() throws {
        let trashed = try self.record.clean(self.record.ago(1), 200)
        let deleted = try self.record.clean(self.record.ago(1), 200, to: .forGood)
        let back = try self.record.putBack(trashed, on: self.record.ago(0))
        #expect(self.record.summary([trashed]).mayBeInTrash)
        #expect(!self.record.summary([deleted]).mayBeInTrash)
        #expect(!self.record.summary([trashed, back, deleted]).mayBeInTrash)
        #expect(self.record.summary([deleted], broken: 1).mayBeInTrash)
        #expect(try self.record.summary([self.record.clean(self.record.ago(1), nil)]).mayBeInTrash)
    }

    @Test
    func `an amount nobody knows makes the number "at least", or unknown when none is known`() throws {
        let known = try self.record.clean(self.record.ago(5), 1000)
        let partly = try self.record.clean(self.record.ago(4), 200, atLeast: true)
        let unknown = try self.record.clean(self.record.ago(1), nil)
        let some = self.record.summary([known, partly, unknown]).figures()
        #expect(some.number == "At least 1.2 GB")
        #expect(some.notes == ["For 2 of 3 cleans, Pengki couldn't tell all that went."])
        let older = try self.record.clean(self.record.ago(10), 1000)
        let none = self.record.summary([older, unknown]).figures()
        #expect(none.number == "Unknown" && !none.isNothing)
        #expect(none.notes == ["Pengki couldn't tell all that went."])
        let nothing = self.record.summary([older]).figures()
        #expect(nothing.number == "Nothing" && nothing.isNothing)
    }

    @Test
    func `lines nobody can read may be cleans or Put Backs, so the number is only about right`() throws {
        let lines = try [self.record.clean(self.record.ago(6), 1000, atLeast: true)]
        let summary = self.record.summary(lines, broken: 1, newer: 2).figures()
        #expect(summary.number == "About 1.0 GB")
        #expect(summary.notes == [
            "Pengki couldn't tell all that went.",
            "1 entry in the record is damaged, so this can be more or less.",
            "2 entries in the record are from a newer Pengki, so this can be more or less.",
        ])
        let older = try [self.record.clean(self.record.ago(20), 1000)]
        #expect(self.record.summary(older, broken: 1).figures().number == "Unknown")
        let unwritten = try self.record.summary([self.record.clean(self.record.ago(6), 1000)], unwritten: 1).figures()
        #expect(unwritten.number == "About 1.0 GB")
        #expect(unwritten.notes == ["A clean or Put Back couldn't be written down, so this can be more or less."])
        // Its clean is one of those: it doesn't take from another day's.
        let orphan = try self.record.putBack(self.record.clean(self.record.ago(3), 700), on: self.record.ago(2))
        #expect(self.record.summary(lines + [orphan], broken: 1).whole.sum?.kilobytes == 1_000_000)
    }
}
