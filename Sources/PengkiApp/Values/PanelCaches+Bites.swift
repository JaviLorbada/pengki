import PengkiKit

/// The bites a clean takes out of the panel's ring: the window's, but a piece
/// here is a whole row, so what goes of all its items is one run of bites.
extension PanelCaches {
    /// Each row's share of the ring. What a clean took keeps its place until
    /// that clean ends, and `keepingCleaned` keeps it after, while the last
    /// chunks still fly.
    func shares(keepingCleaned: Bool = false) -> [Double] {
        // By each row's own size: the shares of its items, small ones drawn
        // larger, would add up to more than a bigger row of one item gets.
        ChartScale.shares(PanelEntry.allCases.map { entry in
            Double(self.size(of: entry, keepingCleaned: keepingCleaned || self.tally.isCleaning))
        })
    }

    /// The pieces a clean eats, where the ring had them as it began, each as
    /// far as it has got: `removedBytes` says how much of an item is gone.
    func bites(removedBytes: (Item) -> Int64) -> [RingBite] {
        var start = 0.0
        return zip(PanelEntry.allCases, self.shares(keepingCleaned: true)).compactMap { entry, share in
            defer { start += share }
            guard let taken = self.taken(of: entry), let item = entry.items.first else {
                return nil
            }

            return RingBite(
                item: item,
                start: start,
                end: start + taken.portion(of: share),
                itemEnd: start + share,
                eaten: self.eaten(of: entry, taking: taken.taking, removedBytes: removedBytes),
            )
        }
    }

    /// What the clean takes of a row: of the items it got to, and of those it
    /// is still to get to. Nil until it starts on the first.
    func taken(of entry: PanelEntry) -> CleanShare? {
        let going = self.going(entry)
        guard !going.isEmpty else {
            return nil
        }

        let taking = going.reduce(0) { $0 + ($1.share?.taking ?? 0) }
            + self.next(entry).reduce(0) { $0 + $1.kilobytes }
        return CleanShare(before: self.size(of: entry, keepingCleaned: true), taking: taking)
    }

    /// How far the clean has got with a row, as `RingBite.eaten` counts it.
    private func eaten(of entry: PanelEntry, taking: Int64, removedBytes: (Item) -> Int64) -> Double {
        let going = self.going(entry)
        guard !self.next(entry).isEmpty || going.contains(where: { self.tally.eaten($0) != 2 }) else {
            return 2
        }

        let gone = going.reduce(0.0) { gone, row in
            let part = self.tally.eaten(row) == 2 ? 1 : row.cleaningProgress(removedBytes: removedBytes(row.item)) ?? 0
            return gone + part * Double(row.share?.taking ?? 0)
        }
        return min(1, gone / Double(max(taking, 1)))
    }

    private func going(_ entry: PanelEntry) -> [ScanRow] {
        self.found(entry).filter { self.tally.eaten($0) != nil }
    }

    private func next(_ entry: PanelEntry) -> [ScanRow] {
        guard self.tally.isCleaning else {
            return []
        }

        return self.found(entry).filter { $0.isLive && $0.share == nil && self.cleaning.contains($0.item) }
    }

    private func size(of entry: PanelEntry, keepingCleaned: Bool) -> Int64 {
        self.found(entry).reduce(0) { size, row in
            let before = keepingCleaned ? row.share?.before : nil
            return size + (before ?? self.tally.kilobytes(of: [row.item]))
        }
    }
}
