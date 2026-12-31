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
    /// The part whose line it is, or that a tick on its line cleans.
    let line: ItemPart
    /// The part that was opened: `line`, or a folder in it.
    private let opened: ItemPart
    /// What the line says, for VoiceOver too.
    let note: String

    /// Of the lists the inspector shows now, the one that says the most of
    /// the part has it. Nil when none does, and when the row no longer has
    /// the part: once cleaned, it still shows what went, to put back.
    init?(_ opened: OpenedPart, in row: ScanRow) {
        guard row.state != .cleaned, let result = row.shownResult, let line = opened.line(in: result) else {
            return nil
        }

        if row.showsLists, opened.part != .other, result.keeps(opened.part), !result.isUncounted(opened.part) {
            self.list = .kept
            self.line = line
        } else if row.showsParts {
            self.list = .parts
            self.line = line
        } else if case let .folder(path) = opened.part, result.paths.contains(path),
                  // The only path is listed for being the one opened, unless
                  // it has a line in another list, hidden for now.
                  row.showsPaths || !(PartsListView.lists(result) || result.keeps(opened.part))
        {
            self.list = .paths
            self.line = opened.part
        } else {
            return nil
        }
        self.opened = opened.part
        self.note = opened.note(on: self.line)
    }

    func isLine(_ part: ItemPart?, of list: List) -> Bool {
        part == self.line && list == self.list
    }

    /// Whether it is the folder at `path` under Kept, which a tick cleans as
    /// `part`. Each has a line of its own there, also where one tick cleans
    /// several. A shared cache is opened as its part, not as a folder.
    func isKept(_ path: String, _ part: ItemPart) -> Bool {
        self.list == .kept && [.folder(path), part].contains(self.opened)
    }
}
