import Observation
import PengkiKit
@testable import PengkiApp

/// What is ticked, as a test sets it.
@MainActor
@Observable
final class FakeMarking: Marking {
    var parts: [Item: Set<ItemPart>] = [:]
    var folders: [Item: Set<UnrecognizedFolder>] = [:]
    var canTickParts = true
    private(set) var cleanedItems: [Item] = []

    func markedParts(of item: Item) -> Set<ItemPart> {
        self.parts[item] ?? []
    }

    func setMarked(_ part: ItemPart, of item: Item, _ isMarked: Bool) {
        if isMarked {
            self.parts[item, default: []].insert(part)
        } else {
            self.parts[item]?.remove(part)
        }
    }

    func toggle(_ part: ItemPart, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(part, of: item, !self.markedParts(of: item).contains(part))
    }

    func cleaned(_ item: Item) {
        self.cleanedItems.append(item)
    }

    func cleaned(_ parts: Set<ItemPart>, of item: Item) {
        self.parts[item]?.subtract(parts)
    }

    func markedFolders(of item: Item) -> Set<UnrecognizedFolder> {
        self.folders[item] ?? []
    }

    func setMarked(_ folder: UnrecognizedFolder, of item: Item, _ isMarked: Bool) {
        // One Pengki never cleans can't be ticked, as in `MarksModel`.
        self.folders[item] = isMarked && folder.protection == nil
            ? self.markedFolders(of: item).union([folder])
            : self.markedFolders(of: item).subtracting([folder])
    }

    func toggle(_ folder: UnrecognizedFolder, of item: Item) {
        guard self.canTickParts else {
            return
        }

        self.setMarked(folder, of: item, !self.markedFolders(of: item).contains(folder))
    }

    func cleaned(_ folder: UnrecognizedFolder, of item: Item) {
        self.folders[item]?.remove(folder)
    }
}
