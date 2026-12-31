import PengkiKit

/// One item's row: what state it is in, what the scan found, and, during a
/// clean, how much is gone. `ScanModel` holds one per item; only it changes them.
struct ScanRow: Identifiable {
    enum State: Equatable {
        case waiting
        case measuring
        case measured
        /// The scan stopped before reaching it.
        case notMeasured
        case cleaning
        /// Moved to the Trash or deleted; `outcome` says which.
        case cleaned
    }

    let item: Item
    var state: State = .waiting
    var result: ItemResult?
    var progressBytes: Int64 = 0
    /// While cleaning parts of it, what they take of its size; the whole
    /// otherwise.
    var cleaningKilobytes: Int64?
    /// What the clean takes besides, of folders its size doesn't count.
    var cleaningUncounted: Int64 = 0
    var outcome: CleanOutcome?
    /// What the clean that runs, or ran last, takes of it; nil when that
    /// clean left it alone. The ring keeps its segment in place until the
    /// clean ends.
    var share: CleanShare?

    /// What the last scan found, shown dimmed until this scan reaches the item.
    var previous: ItemResult?

    var id: Item {
        self.item
    }

    var kilobytes: Int64 {
        self.result?.kilobytes ?? self.progressBytes / 1024
    }

    /// While cleaning, what is still on disk once `removedBytes` of its size
    /// are gone.
    /// The count lives in `ScanModel`, apart from the rows, so it can change
    /// without every view that reads the rows redrawing.
    func leftKilobytes(removedBytes: Int64) -> Int64 {
        let taking = self.cleaningKilobytes ?? self.kilobytes
        return max(0, self.kilobytes - min(taking, removedBytes / 1024))
    }

    /// How far deleting what counts has got, once it has removed something;
    /// moving to the Trash takes no time and has none.
    func cleaningProgress(removedBytes: Int64) -> Double? {
        self.progress(removedBytes, of: self.cleaningKilobytes ?? self.kilobytes)
    }

    /// How far deleting all that goes has got, folders that don't count too.
    func cleaningProgress(removedInAll: Int64) -> Double? {
        self.progress(removedInAll, of: (self.cleaningKilobytes ?? self.kilobytes) + self.cleaningUncounted)
    }

    private func progress(_ removedBytes: Int64, of total: Int64) -> Double? {
        guard self.state == .cleaning, removedBytes > 0, total > 0 else {
            return nil
        }

        return min(1, Double(removedBytes / 1024) / Double(total))
    }

    /// The size to show now: the new size once measured, the running count
    /// while measuring, the last scan's size before that.
    var shownKilobytes: Int64 {
        switch self.state {
        case .measured,
             .cleaning,
             .cleaned:
            self.result?.kilobytes ?? 0
        case .measuring:
            self.progressBytes / 1024
        case .waiting:
            self.previous.map { $0.isEmpty ? 0 : $0.kilobytes } ?? 0
        case .notMeasured:
            0
        }
    }

    /// Showing the last scan's size, not this scan's.
    var showsPrevious: Bool {
        self.state == .waiting && self.previous != nil
    }

    /// Whether the last scan found something of it.
    var wasThere: Bool {
        (self.previous?.kilobytes ?? 0) > 0
    }

    /// Being measured and already counting.
    var isCounting: Bool {
        self.state == .measuring && self.progressBytes > 0
    }

    /// The result the inspector describes: this scan's, or the last one's.
    var shownResult: ItemResult? {
        self.result ?? self.previous
    }

    /// Measured, with something to reclaim.
    var isLive: Bool {
        self.state == .measured && !(self.result?.isEmpty ?? true)
    }

    /// What cleaning it costs afterwards; nil when this scan, or the last one
    /// until this one reaches it, found nothing to clean.
    var cleaningCost: CleaningCost? {
        self.shownResult?.isEmpty == true ? nil : self.item.cleaningCost
    }

    var sizeKnown: Bool {
        self.result?.sizeKnown ?? true
    }

    /// What the scan found that is still there: nothing once it's cleaned.
    var remaining: ItemResult? {
        guard self.state == .cleaned, var left = self.result else {
            return self.result
        }

        left.paths = []
        left.kilobytes = 0
        left.derivedData = nil
        return left
    }

    /// How many folders this scan kept, each for a git repository in it or a
    /// worktree's commits.
    var keptCount: Int {
        self.result?.kept?.count ?? 0
    }

    /// Whether cleaning it takes one of the folders this scan kept: any
    /// of them when it goes whole, or one of `parts`.
    func cleanTakesKeptFolder(_ parts: Set<ItemPart>) -> Bool {
        guard let result else {
            return false
        }

        return parts.isEmpty ? self.keptCount > 0 : parts.contains(where: result.keeps)
    }

    /// Measured at some point, whatever happened since.
    var wasMeasured: Bool {
        [.measured, .cleaning, .cleaned].contains(self.state)
    }

    /// The row as the next clean finds it, nothing taken by the last.
    var forNextClean: ScanRow {
        var row = self
        row.share = nil
        return row
    }

    /// Being cleaned of folders the scan didn't measure, and nothing else:
    /// the ring keeps the segment as it is.
    var losesNothingMeasured: Bool {
        self.state == .cleaning && self.cleaningKilobytes == 0
    }

    /// The row as a clean starts on it, whole or only `kilobytes` of it, with
    /// `uncounted` more of folders that don't count. With 0, what the same clean
    /// took of it before stays its share.
    func startingClean(of kilobytes: Int64?, uncounted: Int64 = 0) -> ScanRow {
        var row = self
        row.state = .cleaning
        row.cleaningKilobytes = kilobytes
        row.cleaningUncounted = uncounted
        if self.share == nil || !row.losesNothingMeasured {
            row.share = CleanShare(before: self.kilobytes, taking: kilobytes ?? self.kilobytes)
        }
        return row
    }

    /// The row once the whole of it went, with `outcome`; nil when nothing
    /// was removed. The ring eats all of it, also when some of its folders
    /// were already gone.
    func finishingClean(with outcome: CleanOutcome?) -> ScanRow {
        var row = self
        guard let outcome else {
            row.state = .measured
            row.share = nil
            return row
        }

        row.state = .cleaned
        row.outcome = outcome
        row.share = self.share.map { CleanShare(before: $0.before, taking: $0.before) }
        return row
    }

    /// The row once parts of it went, `took` in size, and `left` stays. When
    /// nothing does, as the rest was already gone, the ring eats all of it.
    func finishingParts(left: ItemResult, took: Int64) -> ScanRow {
        var row = self
        row.result = left
        row.state = .measured
        row.cleaningKilobytes = nil
        if !self.losesNothingMeasured {
            row.share = self.share.map { share in
                CleanShare(before: share.before, taking: left.isEmpty && took > 0 ? share.before : took)
            }
        }
        return row
    }

    var canPutBack: Bool {
        self.state == .cleaned && (self.outcome?.canPutBack ?? false)
    }
}

#if DEBUG
extension ScanRow {
    /// The row as it was while its scan ran: a third measured when
    /// `isMeasuring`, still to come otherwise. For tests and screenshots.
    func rewound(isMeasuring: Bool) -> ScanRow {
        var row = self
        row.previous = self.result
        row.progressBytes = isMeasuring ? self.kilobytes * 1024 / 3 : 0
        row.state = isMeasuring ? .measuring : .waiting
        row.result = nil
        return row
    }
}
#endif
