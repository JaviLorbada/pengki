import Foundation
import PengkiKit

/// What the Cleaned screen says of the last 7, 30 or 90 days: a bar for each
/// day or week, what they add up to, and whatever keeps that from being the
/// whole truth.
struct CleanedSummary: Equatable {
    /// The oldest first; the last one ends today.
    let bars: [CleanedBar]
    /// All their days as one.
    let whole: CleanedBar
    /// Whether the record could be read.
    private let isReadable: Bool
    /// Whether it has a line to count from.
    private let hasBegun: Bool
    /// Lines nobody can read, damaged or a newer Pengki's. They may be cleans
    /// or Put Backs, of any day.
    private let broken: Int
    private let newer: Int
    /// Cleans and Put Backs of this session that couldn't be written down.
    private let unwritten: Int

    /// `history` is nil when the record can't be read.
    init(
        _ history: CleanedHistory?,
        unwritten: Int = 0,
        over period: CleanedPeriod,
        now: Date,
        calendar: Calendar,
    ) {
        let lines = Dictionary(grouping: history?.lines ?? []) { calendar.startOfDay(for: $0.counted) }
        // With nothing written yet, it counts from today.
        let began = history?.began ?? now
        let days = (0..<period.days)
            .reversed()
            .compactMap { calendar.date(byAdding: .day, value: -$0, to: now) }
            .map(calendar.startOfDay)
            .map { date in
                let caches = Dictionary(grouping: lines[date] ?? []) { CleanedGroup($0.item) }
                    .mapValues(CleanedSum.init)
                return CleanedDay(date: date, caches: date < calendar.startOfDay(for: began) ? nil : caches)
            }
        let words = CleanedDates(now: now, calendar: calendar)
        // Whole weeks back from today, so the oldest one can be shorter.
        let stretches = stride(from: days.count, to: 0, by: -period.daysInBar)
            .reversed()
            .map { Array(days[max(0, $0 - period.daysInBar)..<$0]) }
        let labels = words.labels(under: stretches.map { $0[0].date }, over: period)
        self.bars = zip(stretches, labels).map { CleanedBar($0, dates: words.dates(of: $0), label: $1) }
        self.whole = CleanedBar(days, dates: words.dates(of: days, since: began, over: period))
        self.isReadable = history != nil
        self.hasBegun = history?.began != nil
        self.broken = history?.broken ?? 0
        self.newer = history?.newer ?? 0
        self.unwritten = unwritten
    }

    /// Whether some of it may still take up space, in the Trash: all the
    /// record knows is that it went there.
    var mayBeInTrash: Bool {
        self.whole.sum?.wentToTrash ?? false || self.missing > 0
    }

    /// What the screen says of `bar`, or with none of all of them.
    func figures(of bar: CleanedBar? = nil) -> CleanedFigures {
        let shown = bar ?? self.whole
        guard self.hasBegun, let sum = shown.sum else {
            return self.withoutSum(shown)
        }

        return CleanedFigures(
            number: sum.text(missing: self.missing),
            isNothing: sum.isNothing && self.missing == 0,
            dates: shown.dates,
            notes: self.notes(on: sum),
            caches: self.caches(of: shown),
        )
    }

    /// Only a record that is there and empty means that nothing was cleaned.
    private func withoutSum(_ shown: CleanedBar) -> CleanedFigures {
        let isEmpty = self.isReadable && !self.hasBegun && self.missing == 0
        let dates = if self.hasBegun {
            shown.dates
        } else if isEmpty {
            "What you clean from now on shows here."
        } else {
            "What was cleaned can't be \(self.unwritten > 0 ? "written down" : "read")."
        }
        return CleanedFigures(
            number: isEmpty ? "Nothing yet" : "Unknown",
            isNothing: true,
            dates: dates,
            notes: [],
            caches: self.caches(of: shown),
        )
    }

    private var missing: Int {
        self.broken + self.newer + self.unwritten
    }

    /// The caches cleaned in any of the days, so they keep their places.
    private func caches(of bar: CleanedBar) -> [CleanedCache] {
        CleanedGroup.allCases
            .filter { self.whole.caches?[$0].map { !$0.isNothing } ?? false }
            .map { group in
                let sum = bar.caches?[group]
                return CleanedCache(group: group, size: sum.flatMap { $0.isNothing ? nil : $0.text() })
            }
    }

    private func notes(on sum: CleanedSum) -> [String] {
        var notes: [String] = []
        if sum.unsure > 0 {
            let which = sum.cleans > 1 ? "For \(sum.unsure) of \(sum.cleans) cleans, " : ""
            notes.append("\(which)\(ProductInfo.name) couldn't tell all that went.")
        }
        for (count, what) in [(self.broken, "damaged"), (self.newer, "from a newer \(ProductInfo.name)")]
            where count > 0
        {
            let entries = count == 1 ? "1 entry in the record is" : "\(count) entries in the record are"
            notes.append("\(entries) \(what), so this can be more or less.")
        }
        if self.unwritten > 0 {
            let times = self.unwritten == 1 ? "A clean or Put Back" : "\(self.unwritten) cleans or Put Backs"
            notes.append("\(times) couldn't be written down, so this can be more or less.")
        }
        if sum.putBack > 0 {
            notes.append("\(SizeText.of(kilobytes: sum.putBack)) you put back isn't counted.")
        }
        return notes
    }
}
