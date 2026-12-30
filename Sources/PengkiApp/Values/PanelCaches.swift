import PengkiKit

/// The rows of the menu bar panel. Their sizes add up to what is reclaimable.
/// While a scan runs none comes, goes or moves, so a click lands on the row it
/// was meant for: each keeps its last size until the new one is in, and what
/// was found where there was no row waits for the end.
struct PanelCaches {
    private let tally: Tally
    private let isScanning: Bool

    init(_ tally: Tally) {
        let isScanning = tally.rows.contains { $0.state == .waiting || $0.state == .measuring }
        let rows = tally.rows.map { row in
            let isNew = isScanning && row.state == .measured && !row.wasThere
                && PanelEntry.allCases.contains(.apart(row.item))
            return row.state == .measuring || isNew ? ScanRow(item: row.item, previous: row.previous) : row
        }
        self.isScanning = isScanning
        self.tally = Tally(
            order: rows.map(\.item),
            rows: Dictionary(uniqueKeysWithValues: rows.map { ($0.item, $0) }),
        )
    }

    var rows: [PanelCache] {
        PanelEntry.allCases.filter(self.isListed).map { entry in
            PanelCache(entry: entry, kilobytes: self.kilobytes(of: entry), state: self.state(of: entry))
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

    private func found(_ entry: PanelEntry) -> [ScanRow] {
        self.tally.rows.filter { entry.items.contains($0.item) }
    }

    private func state(of entry: PanelEntry) -> PanelCache.State {
        let rows = self.found(entry)
        let isLeft = rows.contains { row in
            row.isLive || row.state == .cleaning || !row.wasMeasured || (row.state == .measured && !row.sizeKnown)
        }
        return !isLeft && rows.contains { $0.state == .cleaned } ? .cleaned : .opens
    }
}
