import Foundation
import Observation
import PengkiKit

/// The Cleaned screen's own state: how many days it looks back, what was
/// cleaned in them, and the bar of its chart pointed at.
@MainActor
@Observable
final class CleanedViewModel {
    /// The header's picker sets it.
    var period: CleanedPeriod = .week {
        didSet {
            self.pointed = nil
        }
    }

    /// The bar pointed at, or walked to with the arrow keys, counted from the
    /// oldest. The numbers are its own meanwhile.
    private(set) var pointed: Int?
    private let record: any CleanedReading
    private let scan: any ScanResults
    private let calendar: Calendar

    init(record: any CleanedReading, scan: any ScanResults, calendar: Calendar = .autoupdatingCurrent) {
        self.record = record
        self.scan = scan
        self.calendar = calendar
    }

    /// Nil until the record was read.
    var summary: CleanedSummary? {
        guard self.record.history != nil || self.record.isUnreadable || self.record.unwritten > 0 else {
            return nil
        }

        return CleanedSummary(
            self.record.history,
            unwritten: self.record.unwritten,
            over: self.period,
            now: self.scan.statusFacts.now,
            calendar: self.calendar,
        )
    }

    /// What the header says under the title: of the Trash when there is
    /// something to say, and otherwise what is counted. Never nothing once the
    /// record was read, or the title would stand off the controls' line.
    var subtitle: String {
        guard let summary else {
            return ""
        }

        if summary.mayBeInTrash {
            return "Some may still be in the Trash."
        }
        return summary.whole.sum.map { !$0.isNothing } ?? false
            ? "None of it is in the Trash."
            : "What you cleaned in the app."
    }

    /// The pointer is over `bar`, or over none.
    func point(at bar: Int?) {
        guard bar != self.pointed else {
            return
        }

        self.pointed = bar.flatMap { self.summary?.bars.indices.contains($0) ?? false ? $0 : nil }
    }

    /// The arrow keys: to the bar `step` further, from today's when there was
    /// none, and no further than the ends.
    func walk(by step: Int) {
        guard let last = self.summary?.bars.indices.last else {
            return
        }

        self.point(at: self.pointed.map { min(max($0 + step, 0), last) } ?? last)
    }

    /// As the screen shows.
    func refresh() async {
        await self.record.refresh()
    }
}
