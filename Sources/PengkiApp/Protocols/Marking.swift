import PengkiKit

/// What is ticked to clean, as a clean reads it and clears what went, and
/// as the inspector's kept folders and those Xcode didn't make are ticked.
///
/// `MarksModel` conforms. `CleaningModel`, `KeptFoldersViewModel` and
/// `UnrecognizedFoldersViewModel` take it.
@MainActor
protocol Marking: AnyObject {
    /// The parts of `item` ticked in its inspector.
    func markedParts(of item: Item) -> Set<ItemPart>
    func setMarked(_ part: ItemPart, of item: Item, _ isMarked: Bool)
    /// The folders Xcode didn't make ticked in the inspector of `item`. No
    /// mark of the item, its parts or everything ticks one.
    func markedFolders(of item: Item) -> Set<UnrecognizedFolder>
    func setMarked(_ folder: UnrecognizedFolder, of item: Item, _ isMarked: Bool)
    /// Parts wait, ticked or not, while a scan or a clean runs.
    var canTickParts: Bool { get }
    /// Ticks the part, or unticks it, unless parts wait.
    func toggle(_ part: ItemPart, of item: Item)
    /// Ticks the folder, or unticks it, unless parts wait.
    func toggle(_ folder: UnrecognizedFolder, of item: Item)
    /// `item` was cleaned, so it can't be ticked any more.
    func cleaned(_ item: Item)
    /// `parts` of `item` were cleaned, so they can't be ticked any more.
    func cleaned(_ parts: Set<ItemPart>, of item: Item)
    /// `folder` was cleaned, so it can't be ticked any more.
    func cleaned(_ folder: UnrecognizedFolder, of item: Item)
}
