import CoreGraphics
import PengkiKit

/// What the window lists, sums and draws, worked out from the rows alone:
/// their order, the totals, each family's share and the ring's weights.
/// A value, so it is checked without a model.
struct Tally {
    /// The rows in the order the scan measures them.
    let rows: [ScanRow]
    private let byItem: [Item: ScanRow]
    private let isCleaning: Bool

    init(order: [Item], rows: [Item: ScanRow], isCleaning: Bool = false) {
        self.rows = order.compactMap { rows[$0] }
        self.byItem = rows
        self.isCleaning = isCleaning
    }

    /// Measured items largest first, then the ones being measured, then the
    /// rest; those two by what the last scan found, so rows keep their places.
    var ordered: [ScanRow] {
        self.ordered(by: \.kilobytes)
    }

    /// In that order, with the measured ones by `size`. Of the same size, the
    /// ones with folders that don't count yet come before those with nothing at
    /// all, and the rest as the scan measures them.
    private func ordered(by size: (ScanRow) -> Int64) -> [ScanRow] {
        let byPrevious = { (a: ScanRow, b: ScanRow) in (a.previous?.kilobytes ?? 0) > (b.previous?.kilobytes ?? 0) }
        let measured = self.rows.filter(\.wasMeasured).sorted {
            (size($0), $0.uncountedKilobytes) > (size($1), $1.uncountedKilobytes)
        }
        return measured + self.rows.filter { $0.state == .measuring }.sorted(by: byPrevious)
            + self.rows.filter { $0.state == .waiting || $0.state == .notMeasured }.sorted(by: byPrevious)
    }

    /// Measured, with something to clean, largest first.
    var live: [ScanRow] {
        self.ordered.filter(\.isLive)
    }

    /// The live rows among `marked`, largest first.
    func marked(_ marked: Set<Item>) -> [ScanRow] {
        self.live.filter { marked.contains($0.item) }
    }

    /// Rows whose size counts toward the totals on screen: measured with
    /// something to reclaim, counting up, still showing the last scan, or
    /// being cleaned, whole until they are gone. The ring's total counts
    /// down apart from them (`OverviewViewModel.leftKilobytes`).
    private var counted: [ScanRow] {
        self.ordered.filter { $0.isLive || $0.isCounting || $0.showsPrevious || $0.state == .cleaning }
    }

    /// The total on screen: this scan's sizes where it has them, the running
    /// counts, and the last scan's sizes for what it hasn't reached yet.
    var reclaimableKilobytes: Int64 {
        self.counted.reduce(0) { $0 + $1.shownKilobytes }
    }

    func kilobytes(of family: Family) -> Int64 {
        self.kilobytes(of: family.items)
    }

    func kilobytes(of items: [Item]) -> Int64 {
        self.counted.filter { items.contains($0.item) }.reduce(0) { $0 + $1.shownKilobytes }
    }

    /// What each family takes of the legend's bar: the sum of its items'
    /// shares, with small items drawn larger (`ChartScale`), as the ring's
    /// inner circle draws it once the scan is done.
    var familyChartShares: [Family: Double] {
        let rows = self.counted
        let shares = ChartScale.shares(rows.map { Double($0.shownKilobytes) })
        return zip(rows, shares).reduce(into: [:]) { $0[$1.0.item.family, default: 0] += $1.1 }
    }

    /// The family's size once anything is known about it, nil before.
    func measuredKilobytes(of family: Family) -> Int64? {
        self.measuredKilobytes(of: family.items)
    }

    func measuredKilobytes(of items: [Item]) -> Int64? {
        let known = items.contains { item in
            guard let row = self.byItem[item] else {
                return false
            }

            return row.wasMeasured || row.isCounting || row.showsPrevious
        }
        return known ? self.kilobytes(of: items) : nil
    }

    /// Whether everything shown for the family comes from the last scan.
    func familyShowsPrevious(_ family: Family) -> Bool {
        self.showsOnlyPrevious(family.items)
    }

    func showsOnlyPrevious(_ items: [Item]) -> Bool {
        let rows = items.compactMap { self.byItem[$0] }
        return rows.contains(where: \.showsPrevious) && !rows.contains { $0.wasMeasured || $0.isCounting }
    }

    /// Whether the totals still lean on the last scan.
    var showsPrevious: Bool {
        self.rows.contains(where: \.showsPrevious)
    }

    var measuredCount: Int {
        self.rows.filter(\.wasMeasured).count
    }

    /// Items the scan stopped before reaching.
    var notMeasuredCount: Int {
        self.rows.count(where: { $0.state == .notMeasured })
    }

    var measuringItems: [Item] {
        self.rows.filter { $0.state == .measuring }.map(\.item)
    }

    /// How far the scan has got, from 0 to 1.
    var progress: Double {
        self.rows.isEmpty ? 0 : Double(self.measuredCount) / Double(self.rows.count)
    }

    /// The weight a ring segment gets: its size once measured, otherwise what
    /// it took last time or the average so far, so the ring is whole from the start.
    /// What a clean took keeps its place until that clean ends, and then
    /// the ring closes up; `keepingCleaned` keeps it while it still
    /// fades.
    func chartWeight(_ row: ScanRow, keepingCleaned: Bool = false) -> Double {
        if let share = row.share, self.isCleaning || keepingCleaned {
            return Double(max(share.before, 0))
        }
        switch row.state {
        case .cleaned:
            return 0
        case .measured,
             .cleaning:
            return Double(max(row.kilobytes, 0))
        case .notMeasured:
            return 0
        case .measuring where row.progressBytes > 0:
            return Double(row.progressBytes / 1024)
        case .waiting,
             .measuring:
            if let previous = row.previous {
                return Double(max(previous.kilobytes, 1))
            }
            let measured = self.rows.filter(\.wasMeasured)
            let total = measured.reduce(0) { $0 + Double($1.kilobytes) }
            return measured.isEmpty || total == 0 ? 1 : total / Double(measured.count)
        }
    }
}

// MARK: The bites

extension Tally {
    /// How far a clean has eaten the row's segment (`RingBite.eaten`): not
    /// at all while it deletes it, as `OverviewViewModel.ringBites` feeds
    /// in how far it has got, and nil while the ring draws it as it is, as
    /// it does an item the clean couldn't take anything of.
    func eaten(_ row: ScanRow) -> Double? {
        guard let share = row.share, share.taking > 0 else {
            return nil
        }

        switch row.state {
        case .cleaning:
            return row.losesNothingMeasured ? 2 : 0
        case .cleaned,
             .measured:
            return 2
        default:
            return nil
        }
    }

    /// What the clean that runs, or ran last, takes of a row's segment that
    /// is `weight` of the ring, when only parts of it go: none of it once that
    /// clean has ended, and nil when it eats the row whole or not at all.
    func eatenWeight(of row: ScanRow, in weight: Double) -> Double? {
        guard let share = row.share, !share.isWhole, self.eaten(row) != nil else {
            return nil
        }

        return self.isCleaning ? share.portion(of: weight) : 0
    }

    /// The segments a clean eats, where the ring had them as it began, or
    /// the start of one it takes only parts of.
    var ringBites: [RingBite] {
        let rows = Family.allCases.flatMap { $0.items.compactMap { self.byItem[$0] } }
        let shares = ChartScale.shares(rows.map { self.chartWeight($0, keepingCleaned: true) })
        var start = 0.0
        return zip(rows, shares).compactMap { row, share in
            defer { start += share }
            guard let eaten = self.eaten(row), let taken = row.share else {
                return nil
            }

            return RingBite(
                item: row.item,
                start: start,
                end: start + taken.portion(of: share),
                itemEnd: start + share,
                eaten: eaten,
            )
        }
    }
}

// MARK: The blocks

extension Tally {
    /// Each item's block in a treemap of `size` points, largest first, small
    /// ones drawn larger so they stay visible (`ChartScale`). As in the
    /// ring, what a clean took keeps its place until that clean ends, and
    /// `keepingCleaned` keeps it after.
    func blockCells(in size: CGSize, keepingCleaned: Bool = false) -> [Treemap.Cell<Item>] {
        let keepsPlaces = self.isCleaning || keepingCleaned
        // An item that lost a part keeps the place of the size it had.
        let rows = self.ordered { keepsPlaces ? $0.share?.before ?? $0.kilobytes : $0.kilobytes }
        let blocks = rows.compactMap { row -> (id: Item, weight: Double)? in
            if row.share != nil, keepsPlaces {
                return (id: row.item, weight: self.chartWeight(row, keepingCleaned: true))
            }
            guard row.isLive || row.isCounting || (row.showsPrevious && row.shownKilobytes > 0) else {
                return nil
            }

            return (id: row.item, weight: Double(row.shownKilobytes))
        }
        let shares = ChartScale.shares(blocks.map(\.weight))
        return Treemap.squarify(zip(blocks, shares).map { (id: $0.id, weight: $1) }, in: size)
    }

    /// The blocks a clean eats, whole or in part.
    var blockBites: [BlockBite] {
        self.rows.compactMap { row in
            guard let eaten = self.eaten(row), let share = row.share else {
                return nil
            }

            return BlockBite(item: row.item, portion: share.fraction, eaten: eaten)
        }
    }
}

/// The sizes the sidebar shows for the listings.
extension Extras {
    var xcodesKilobytes: Int64 {
        self.xcodes.reduce(0) { $0 + $1.kilobytes }
    }

    var runtimesKilobytes: Int64 {
        self.runtimes.reduce(0) { $0 + $1.kilobytes }
    }

    var simulatorsKilobytes: Int64 {
        self.simulators.reduce(0) { $0 + $1.kilobytes }
    }

    /// All of them, since any can go.
    var worktreesKilobytes: Int64 {
        self.worktrees.reduce(0) { $0 + $1.kilobytes }
    }
}

extension AndroidReport {
    var studiosKilobytes: Int64 {
        Self.total(self.studios)
    }

    var sdkKilobytes: Int64 {
        Self.total(self.sdkEntries + self.emulators)
    }

    var gradleCachesKilobytes: Int64 {
        Self.total(self.gradleCaches)
    }

    private static func total(_ entries: [AndroidEntry]) -> Int64 {
        entries.reduce(0) { $0 + $1.kilobytes }
    }
}
