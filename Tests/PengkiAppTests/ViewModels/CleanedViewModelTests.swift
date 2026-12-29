import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Cleaned screen")
struct CleanedViewModelTests {
    private let record = FakeCleanedReading()
    private let scan = FakeScanResults()

    private func model() -> CleanedViewModel {
        CleanedViewModel(record: self.record, scan: self.scan)
    }

    private func line(daysAgo: Double, to: CleanedLine.Destination = .trash) -> CleanedLine {
        CleanedLine(
            date: self.scan.statusFacts.now.addingTimeInterval(-daysAgo * 86400),
            item: .npmCache,
            kilobytes: 1000,
            to: to,
            by: .app,
        )
    }

    @Test
    func `it adds up the days the picker asks for, back from the app's clock`() {
        self.record.history = CleanedHistory(lines: [100, 60, 20, 2].map { self.line(daysAgo: $0) })
        let model = self.model()
        let sums = CleanedPeriod.allCases.map { period in
            model.period = period
            return model.summary?.whole.sum?.kilobytes
        }
        #expect(sums == [1000, 2000, 3000])

        model.period = .week
        self.scan.statusFacts.now += 10 * 86400
        #expect(model.summary?.whole.sum?.kilobytes == 0)
        self.record.unwritten = 1
        #expect(model.summary?.figures().number == "Unknown")
    }

    @Test
    func `with nothing to add up it says why, and that nothing was cleaned only when it knows`() async {
        let model = self.model()
        #expect(model.summary == nil && model.subtitle.isEmpty, "not read yet")
        await model.refresh()
        #expect(self.record.refreshes == 1)

        self.record.history = CleanedHistory(lines: [])
        #expect(self.said(by: model) == ["Nothing yet", "What you clean from now on shows here."])
        #expect(model.subtitle == "What you cleaned in the app.")
        self.record.history = CleanedHistory(lines: [], broken: 1)
        #expect(self.said(by: model) == ["Unknown", "What was cleaned can't be read."])
        (self.record.history, self.record.isUnreadable) = (nil, true)
        #expect(self.said(by: model) == ["Unknown", "What was cleaned can't be read."])
        self.record.unwritten = 1
        #expect(self.said(by: model) == ["Unknown", "What was cleaned can't be written down."])
    }

    private func said(by model: CleanedViewModel) -> [String] {
        model.summary.map { [$0.figures().number, $0.figures().dates] } ?? []
    }

    @Test
    func `the arrows walk the bars from today's, stop at the ends, and start over with another period`() {
        let model = self.model()
        model.walk(by: 1)
        #expect(model.pointed == nil, "no bars yet")
        self.record.history = CleanedHistory(lines: [self.line(daysAgo: 100)])
        var walked: [Int?] = []
        for step in [-1, 1, -1, -1] {
            model.walk(by: step)
            walked.append(model.pointed)
        }
        #expect(walked == [6, 6, 5, 4])
        for _ in 0..<9 {
            model.walk(by: -1)
        }
        #expect(model.pointed == 0)
        model.period = .month
        #expect(model.pointed == nil)
        model.point(at: 29)
        #expect(model.pointed == 29)
        model.point(at: 30)
        #expect(model.pointed == nil, "a month has 30")
    }

    @Test
    func `the header says that some may be in the Trash, unless none of it can be`() throws {
        let model = self.model()
        self.record.history = CleanedHistory(lines: [self.line(daysAgo: 1)])
        #expect(model.subtitle == "Some may still be in the Trash.")
        self.record.history = CleanedHistory(lines: [self.line(daysAgo: 1, to: .forGood)])
        #expect(model.subtitle == "None of it is in the Trash.")
        self.record.history = CleanedHistory(lines: [self.line(daysAgo: 20)])
        #expect(model.subtitle == "What you cleaned in the app.", "nothing in these days")
        let clean = self.line(daysAgo: 1)
        self.record.history = try CleanedHistory(lines: [clean, CleanedRecord().putBack(clean, on: clean.date)])
        #expect(model.subtitle == "What you cleaned in the app.", "all of it is back")
    }
}
