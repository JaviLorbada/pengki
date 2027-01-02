import Observation
import PengkiKit

/// What is ticked to clean: whole items in the list, and parts of an item
/// in its inspector. Only you tick them: a scan never does.
@MainActor
@Observable
final class MarksModel: Marking {
    private(set) var marked: Set<Item> = []
    /// Parts of items ticked in the inspector, cleaned on their own.
    private(set) var partMarks: [Item: Set<ItemPart>] = [:]
    /// Folders Xcode didn't make, each ticked by itself.
    private var folderMarks: [Item: Set<UnrecognizedFolder>] = [:]
    private let scan: any ScanResults

    init(scan: any ScanResults) {
        self.scan = scan
    }

    /// The ticked rows that can be cleaned, largest first: of the cache on
    /// show, or of all when the list shows them all. What isn't on show stays
    /// ticked and out of the clean, so nothing goes that you can't see.
    func markedRows(in family: Family?) -> [ScanRow] {
        self.scan.tally.marked(self.marked).filter { family == nil || $0.item.family == family }
    }

    func setMarked(_ item: Item, _ isMarked: Bool) {
        if isMarked {
            self.marked.insert(item)
        } else {
            self.marked.remove(item)
        }
    }

    /// Ticks the item, or unticks it if it is ticked: Space on its row. One
    /// with nothing to clean stays unticked.
    func toggle(_ item: Item) {
        guard self.scan.tally.live.contains(where: { $0.item == item }) else {
            return
        }

        self.setMarked(item, !self.marked.contains(item))
    }

    /// Ticks everything with something to clean in the cache on show, or in
    /// all. The other caches' marks stay as they are.
    func markAll(in family: Family?) {
        self.markNone(in: family)
        self.marked.formUnion(self.scan.tally.live.map(\.item).filter { family == nil || $0.family == family })
    }

    /// Unticks the cache on show, or all.
    func markNone(in family: Family?) {
        self.marked = family.map { family in self.marked.filter { $0.family != family } } ?? []
    }

    /// A new scan: nothing ticked.
    func reset() {
        self.marked = []
        self.partMarks = [:]
        self.folderMarks = [:]
    }

    /// `item` was cleaned, so it can't be ticked any more.
    func cleaned(_ item: Item) {
        self.marked.remove(item)
    }

    /// `item` was measured again: what it doesn't list any more, as it moved,
    /// can't be ticked, and neither can an item with nothing left to clean.
    func measuredAgain(_ item: Item) {
        guard let row = self.scan.tally.rows.first(where: { $0.item == item }), let result = row.result else {
            return
        }

        if !row.isLive {
            self.marked.remove(item)
        }
        self.partMarks[item] = self.partMarks[item]?.filter(result.lists)
        let folders = Set(result.unrecognized?.map(\.path) ?? [])
        self.folderMarks[item] = self.folderMarks[item]?.filter { folders.contains($0.path) }
    }

    // MARK: Parts

    func markedParts(of item: Item) -> Set<ItemPart> {
        self.partMarks[item] ?? []
    }

    func setMarked(_ part: ItemPart, of item: Item, _ isMarked: Bool) {
        if isMarked {
            self.partMarks[item, default: []].insert(part)
        } else {
            self.partMarks[item]?.remove(part)
        }
    }

    /// Whether a clean of what is ticked in `item`, or of all of it, would
    /// leave `part`: others are ticked, or it doesn't count, and it isn't.
    func leaves(_ part: ItemPart, of item: Item) -> Bool {
        let ticked = self.markedParts(of: item)
        let takesAll = ticked.isEmpty && self.markedFolders(of: item).isEmpty
        let result = self.scan.tally.rows.first { $0.item == item }?.result
        return !ticked.contains(part) && (!takesAll || result?.isUncounted(part) == true)
    }

    /// Parts wait, ticked or not, while a scan or a clean runs.
    var canTickParts: Bool {
        !self.scan.statusFacts.isScanning && !self.scan.isCleaning
    }

    /// Ticks the part, or unticks it if it is ticked: Space on its line in
    /// the inspector. Waits, as its box does, while a scan or a clean runs.
    func toggle(_ part: ItemPart, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(part, of: item, !self.markedParts(of: item).contains(part))
    }

    /// `parts` of `item` were cleaned, so they can't be ticked any more.
    func cleaned(_ parts: Set<ItemPart>, of item: Item) {
        self.partMarks[item]?.subtract(parts)
    }
}

// MARK: Folders Xcode didn't make

extension MarksModel {
    func markedFolders(of item: Item) -> Set<UnrecognizedFolder> {
        self.folderMarks[item] ?? []
    }

    /// One Pengki never cleans is never ticked.
    func setMarked(_ folder: UnrecognizedFolder, of item: Item, _ isMarked: Bool) {
        if isMarked, folder.protection == nil {
            self.folderMarks[item, default: []].insert(folder)
        } else {
            self.folderMarks[item]?.remove(folder)
        }
    }

    /// Ticks the folder, or unticks it. Waits, as a part does, while a scan
    /// or a clean runs.
    func toggle(_ folder: UnrecognizedFolder, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(folder, of: item, !self.markedFolders(of: item).contains(folder))
    }

    func cleaned(_ folder: UnrecognizedFolder, of item: Item) {
        self.folderMarks[item]?.remove(folder)
    }
}
