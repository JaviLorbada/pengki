import PengkiKit

/// The rows of the menu bar panel, which of them are ticked, and what those
/// take. The rows' sizes add up to what is reclaimable, and the ticked ones'
/// to what they take: only what the Trash can give back. While a scan runs no
/// row comes, goes or moves, so a click lands on the one it was meant for: each
/// keeps its last size until the new one is in, and what was found where there
/// was no row waits for the end.
struct PanelCaches {
    /// The caches ticked: as chosen, or the three biggest while no one has,
    /// and none until a first scan has ended and can tell which those are.
    let ticked: Set<Family>
    let tally: Tally
    /// What the panel's clean that runs is to take.
    let cleaning: [Item]
    private let isScanning: Bool

    init(_ tally: Tally, chosen: Set<Family>?, cleaning: [Item] = []) {
        let unmeasured = tally.rows.filter { $0.state == .waiting || $0.state == .measuring }
        let isScanning = !unmeasured.isEmpty
        let rows = tally.rows.map { row in
            let isNew = isScanning && row.state == .measured && !row.wasThere
                && PanelEntry.allCases.contains(.apart(row.item))
            return row.state == .measuring || isNew ? ScanRow(item: row.item, previous: row.previous) : row
        }
        let steady = Tally(
            order: rows.map(\.item),
            rows: Dictionary(uniqueKeysWithValues: rows.map { ($0.item, $0) }),
            isCleaning: tally.isCleaning,
        )
        self.cleaning = cleaning
        self.isScanning = isScanning
        self.tally = steady
        let sizes = PanelEntry.allCases
            .filter(\.comesBack)
            .map { (family: $0.family, kilobytes: steady.kilobytes(of: $0.items)) }
        let count = unmeasured.contains { $0.previous == nil } ? 0 : 3
        self.ticked = chosen ?? Set(
            sizes.filter { $0.kilobytes > 0 }.sorted { $0.kilobytes > $1.kilobytes }.prefix(count).map(\.family),
        )
    }

    /// What is ticked and there to clean, largest first.
    var items: [Item] {
        self.taken.map(\.item)
    }

    /// How much that is.
    var kilobytes: Int64 {
        self.taken.reduce(0) { $0 + $1.kilobytes }
    }

    /// Why Clean has to ask first with `running` open; nil when what is
    /// ticked can go to the Trash at once.
    func question(running: Set<DeveloperApp>) -> PanelQuestion? {
        if !running.isEmpty, self.items.contains(where: \.needsXcodeClosed) {
            return .appsOpen(running)
        }

        let kept = self.taken.flatMap { $0.result?.kept ?? [] }
        guard !kept.isEmpty else {
            return nil
        }
        guard kept.allSatisfy({ $0.worktrees != nil }) else {
            return .keptFolder
        }

        return kept.contains { $0.worktrees?.isEmpty == false } ? .keptCommits : .keptUnread
    }

    private var taken: [ScanRow] {
        self.tally.live.filter { self.ticked.contains($0.item.family) && !$0.item.cleanedByItsTool }
    }

    /// The ticks once `family`'s is changed.
    func toggling(_ family: Family) -> Set<Family> {
        self.ticked.symmetricDifference([family])
    }

    var rows: [PanelCache] {
        PanelEntry.allCases.filter(self.isListed).map { entry in
            PanelCache(entry: entry, kilobytes: self.kilobytes(of: entry), state: self.state(of: entry))
        }
    }

    /// The ring's pieces, a row's each: always every one, with 0 for what has
    /// nothing left, since Charts can crash when a sector leaves a ring that
    /// moves.
    var slices: [PanelSlice] {
        zip(PanelEntry.allCases, self.shares()).map { entry, share in
            let eaten = self.tally.isCleaning ? self.taken(of: entry)?.portion(of: share) : nil
            return PanelSlice(entry: entry, share: share, eaten: eaten ?? 0, tone: self.tone(of: entry))
        }
    }

    /// A ticked one stays so once it is cleaned, for the bites still to go in.
    private func tone(of entry: PanelEntry) -> PanelSlice.Tone {
        if self.tally.showsOnlyPrevious(entry.items) {
            return .lastScan
        }
        return entry.comesBack && self.ticked.contains(entry.family) ? .ticked : .unticked
    }

    /// Everything was measured, and nothing is left: no size that couldn't be
    /// told either.
    var hasNothingToClean: Bool {
        !self.tally.rows.isEmpty && self.tally.rows.allSatisfy { row in
            row.state == .cleaned || (row.state == .measured && !row.isLive && row.sizeKnown)
        }
    }

    var reclaimableKilobytes: Int64 {
        self.tally.reclaimableKilobytes
    }

    /// Every cache, and an item apart while there is something of it, or until
    /// a scan has ended and says there is nothing.
    private func isListed(_ entry: PanelEntry) -> Bool {
        entry == .cache(entry.family) || self.tally.kilobytes(of: entry.items) > 0
            || self.found(entry).contains { row in
                row.wasThere && (row.state == .notMeasured || (self.isScanning && row.state == .measured))
            }
    }

    private func kilobytes(of entry: PanelEntry) -> Int64? {
        let kilobytes = self.tally.measuredKilobytes(of: entry.items)
        return kilobytes == 0 && self.found(entry).contains { $0.shownResult?.sizeKnown == false } ? nil : kilobytes
    }

    func found(_ entry: PanelEntry) -> [ScanRow] {
        self.tally.rows.filter { entry.items.contains($0.item) }
    }

    private func state(of entry: PanelEntry) -> PanelCache.State {
        let rows = self.found(entry)
        let isLeft = rows.contains { row in
            row.isLive || row.state == .cleaning || !row.wasMeasured || (row.state == .measured && !row.sizeKnown)
        }
        if !isLeft, rows.contains(where: { $0.state == .cleaned }) {
            return .cleaned
        }
        return entry.comesBack ? .box(isOn: self.ticked.contains(entry.family)) : .opens
    }
}
