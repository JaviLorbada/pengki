import PengkiKit

extension CleaningModel: PanelCleaning {
    func kilobytesInTrash(of items: [Item]) -> Int64? {
        let sizes = items.compactMap { item in
            if let row = self.scan.rows[item], row.canPutBack {
                return row.kilobytes
            }
            // Some of its folders went and others stayed.
            return self.toldPartsClean(of: item).flatMap { $0.canPutBack ? $0.kilobytes : nil }
        }
        return sizes.isEmpty ? nil : sizes.reduce(0, +)
    }

    /// One that can't come back doesn't hold up the others: it can be tried
    /// again, here or in the window.
    func putBack(_ items: [Item]) async {
        for item in items {
            if self.scan.rows[item]?.canPutBack == true {
                await self.putBack(item)
            } else {
                await self.putBackParts(of: item)
            }
        }
    }
}
