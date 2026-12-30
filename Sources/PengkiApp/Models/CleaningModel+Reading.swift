import PengkiKit

/// What the inspector reads of the cleans that can be put back.
extension CleaningModel {
    func lastPartsClean(of item: Item) -> PartsClean? {
        self.partsCleans[item]
    }

    /// What was cleaned of `item` before it was last measured and is still to
    /// put back, the last cleaned first.
    func earlierCleans(of item: Item) -> [EarlierClean] {
        self.earlier.offered(of: item)
    }

    /// The folders Xcode didn't make cleaned since the scan, to put back.
    var unrecognizedCleans: [Item: UnrecognizedClean] {
        self.unrecognized.cleans
    }
}
