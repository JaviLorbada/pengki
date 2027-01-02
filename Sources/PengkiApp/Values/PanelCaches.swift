import PengkiKit

/// The rows of the menu bar panel, which of them are ticked, and what those
/// take: only what the Trash can give back. What an item's own tool deletes for
/// good, Homebrew's and the simulators' without a runtime, the window cleans,
/// and no row, piece or total here counts it. While a scan runs each row keeps
/// its last size until the new one is in.
struct PanelCaches {
    /// A row each, always, so a click lands on the one it was meant for.
    static let families = Family.allCases.filter { !$0.items.allSatisfy(\.cleanedByItsTool) }

    /// The caches ticked: as chosen, or the three biggest while no one has,
    /// and none until a first scan has ended and can tell which those are.
    let ticked: Set<Family>
    /// Of what the panel can clean.
    let tally: Tally
    /// What the panel's clean that runs is to take.
    let cleaning: [Item]
    /// What only the window can clean, less what surely has nothing.
    private let others: [ScanRow]

    init(_ tally: Tally, chosen: Set<Family>?, cleaning: [Item] = []) {
        let here = tally.rows.filter { !$0.item.cleanedByItsTool }
        let rows = here.map { $0.state == .measuring ? ScanRow(item: $0.item, previous: $0.previous) : $0 }
        let steady = Tally(
            order: rows.map(\.item),
            rows: Dictionary(uniqueKeysWithValues: rows.map { ($0.item, $0) }),
            isCleaning: tally.isCleaning,
        )
        self.cleaning = cleaning
        self.tally = steady
        self.others = tally.rows.filter { $0.item.cleanedByItsTool && !Self.hasNothing($0) }
        let sizes = Self.families.map { (family: $0, kilobytes: steady.kilobytes(of: $0)) }
        let isFirstScan = rows.contains { $0.state == .waiting && $0.previous == nil }
        self.ticked = chosen ?? Set(
            sizes.filter { $0.kilobytes > 0 }
                .sorted { $0.kilobytes > $1.kilobytes }
                .prefix(isFirstScan ? 0 : 3)
                .map(\.family),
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
        self.tally.live.filter { self.ticked.contains($0.item.family) }
    }

    /// The ticks once `family`'s is changed.
    func toggling(_ family: Family) -> Set<Family> {
        self.ticked.symmetricDifference([family])
    }

    var rows: [PanelCache] {
        Self.families.map { family in
            PanelCache(family: family, kilobytes: self.kilobytes(of: family), state: self.state(of: family))
        }
    }

    /// The ring's pieces, a row's each: always every one, with 0 for what has
    /// nothing left, since Charts can crash when a sector leaves a ring that
    /// moves. `keepingCleaned` leaves the bites of a clean their place after it.
    func slices(keepingCleaned: Bool = false) -> [PanelSlice] {
        zip(Self.families, self.shares(keepingCleaned: keepingCleaned)).map { family, share in
            let isEaten = keepingCleaned || self.tally.isCleaning
            let eaten = isEaten ? self.taken(of: family)?.portion(of: share) : nil
            return PanelSlice(family: family, share: share, eaten: eaten ?? 0, tone: self.tone(of: family))
        }
    }

    /// A ticked one stays so once it is cleaned, for the bites still to go in.
    private func tone(of family: Family) -> PanelSlice.Tone {
        if self.tally.familyShowsPrevious(family) {
            return .lastScan
        }
        return self.ticked.contains(family) ? .ticked : .unticked
    }

    /// Everything was measured, and nothing is left: no size that couldn't be
    /// told either.
    var hasNothingToClean: Bool {
        !self.tally.rows.isEmpty && self.tally.rows.allSatisfy(Self.hasNothing)
    }

    /// Whether what only the window can clean may have something: also when it
    /// isn't measured yet, or its size couldn't be told.
    var windowMayHaveMore: Bool {
        !self.others.isEmpty
    }

    /// What of that surely has something.
    var leftInWindow: [Item] {
        self.others.filter(\.isLive).map(\.item)
    }

    private static func hasNothing(_ row: ScanRow) -> Bool {
        row.state == .cleaned || (row.state == .measured && !row.isLive && row.sizeKnown)
    }

    var reclaimableKilobytes: Int64 {
        self.tally.reclaimableKilobytes
    }

    private func kilobytes(of family: Family) -> Int64? {
        let kilobytes = self.tally.measuredKilobytes(of: family)
        return kilobytes == 0 && self.found(family).contains { $0.shownResult?.sizeKnown == false } ? nil : kilobytes
    }

    func found(_ family: Family) -> [ScanRow] {
        self.tally.rows.filter { $0.item.family == family }
    }

    private func state(of family: Family) -> PanelCache.State {
        let rows = self.found(family)
        let isLeft = rows.contains { row in
            row.isLive || row.state == .cleaning || !row.wasMeasured || (row.state == .measured && !row.sizeKnown)
        }
        return !isLeft && rows.contains { $0.state == .cleaned }
            ? .cleaned
            : .box(isOn: self.ticked.contains(family))
    }
}
