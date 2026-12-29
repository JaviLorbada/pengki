import PengkiKit

/// Where an item's inspector points out the part opened from the biggest
/// things: on one line of one of its lists, though a folder can be in two.
struct PointedOut: Equatable {
    /// The inspector's lists that can have the part.
    enum List {
        /// Where, the item's paths.
        case paths
        /// Inside or Folders, the parts with their sizes.
        case parts
        /// Kept, the folders with a git repository.
        case kept
    }

    let list: List
    /// The part whose line it is.
    let line: ItemPart
    /// What the line says, for VoiceOver too.
    let note: String

    /// The list that says the most of the part has it. Nil when the row no
    /// longer has it: once cleaned, it still shows what went, to put back.
    init?(_ opened: OpenedPart, in row: ScanRow) {
        guard row.state != .cleaned, let result = row.shownResult, let line = opened.line(in: result) else {
            return nil
        }

        self.list = result.keeps(line) ? .kept : PartsListView.lists(result) ? .parts : .paths
        self.line = line
        self.note = opened.note(in: result)
    }

    func isLine(_ part: ItemPart?, of list: List) -> Bool {
        part == self.line && list == self.list
    }
}
