import PengkiKit

/// What the views read of a clean that runs, and of those that can be put back.
extension CleaningModel {
    var isCleaning: Bool {
        self.scan.isCleaning
    }

    /// The parts clean the inspector tells of: while the item is measured, and
    /// once the rest of it was deleted for good. While the rest is in the
    /// Trash, that comes back first.
    func toldPartsClean(of item: Item) -> PartsClean? {
        guard let row = self.scan.rows[item], row.result != nil, row.wasMeasured, !row.canPutBack else {
            return nil
        }

        return self.partsCleans[item]
    }

    func lastPartsClean(of item: Item) -> PartsClean? {
        self.partsCleans[item]
    }

    /// What was cleaned of `item` before it was last measured and is still to
    /// put back, the last cleaned first.
    func earlierCleans(of item: Item) -> [EarlierClean] {
        self.earlier.offered(of: item)
    }

    /// The items with such a clean, the last cleaned first.
    var earlierCleanedItems: [Item] {
        self.earlier.items
    }

    /// The folders Xcode didn't make cleaned since the scan, to put back.
    var unrecognizedCleans: [Item: UnrecognizedClean] {
        self.unrecognized.cleans
    }

    /// Whether ticked folders are being searched for git repositories, or
    /// were and wait for their turn to be asked about.
    var isChecking: Bool {
        self.unrecognized.isChecking
    }

    /// Stops that search, and with it the clean: nothing is asked.
    func stopChecking() {
        self.unrecognized.stopChecking()
    }
}
