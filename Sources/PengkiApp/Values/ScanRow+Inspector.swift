import PengkiKit

/// Which lists the inspector shows of the row, for the lists and for
/// `PointedOut`, which names one of them.
extension ScanRow {
    /// Whether it lists what the result holds: this scan's, or the last
    /// one's until this scan reaches the item.
    var showsLists: Bool {
        self.wasMeasured || self.showsPrevious
    }

    /// Whether the parts are listed with their sizes.
    var showsParts: Bool {
        self.showsLists && self.shownResult.map { PartsListView.lists($0) && $0.hasPartsToList } ?? false
    }

    /// Whether Where lists the paths: a build item's folders are listed with
    /// their sizes, or not at all.
    var showsPaths: Bool {
        self.shownResult.map { $0.paths.count > 1 && !PartsListView.listsFolders($0) } ?? false
    }
}
