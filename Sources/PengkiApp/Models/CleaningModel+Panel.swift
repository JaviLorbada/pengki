import PengkiKit

extension CleaningModel: PanelCleaning {
    func trash(_ items: [Item]) async {
        self.takenForPanel = []
        await self.performClean(
            items.filter { item in
                !item.cleanedByItsTool && self.scan.rows[item]?.cleanTakesKeptFolder([]) == false
            },
            mode: .trash,
        )
    }

    func kilobytesInTrash(of items: [Item]) -> Int64? {
        let sizes = items.filter(self.takenForPanel.contains).compactMap { item in
            if let row = self.scan.rows[item], row.canPutBack {
                return row.kilobytes
            }
            // Some of its folders went and others stayed.
            return self.toldPartsClean(of: item).flatMap { $0.canPutBack ? $0.kilobytes : nil }
        }
        return sizes.isEmpty ? nil : sizes.reduce(0, +)
    }

    /// One that can't come back doesn't hold up the others: it can be tried
    /// again, here or in the window. One notice tells of all of them.
    func putBack(_ items: [Item]) async {
        var all = PutBackOutcome()
        for item in items where self.takenForPanel.contains(item) {
            let isWhole = self.scan.rows[item]?.canPutBack == true
            all = await all.adding(isWhole ? self.bringBack(item) : self.bringPartsBack(of: item))
        }
        self.tell(all)
    }
}
