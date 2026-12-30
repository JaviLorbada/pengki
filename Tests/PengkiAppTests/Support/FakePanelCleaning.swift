import PengkiKit
@testable import PengkiApp

/// A clean as the menu bar panel asks for it. It records what was asked, and
/// nothing is cleaned.
@MainActor
final class FakePanelCleaning: PanelCleaning {
    var canAsk = true
    private(set) var requests: [[Item]] = []
    private(set) var trashed: [[Item]] = []
    private(set) var putBacks: [[Item]] = []
    /// How much of whatever it is asked about is in the Trash.
    var inTrash: Int64?
    /// Called as items go to the Trash, for a test to leave some alone.
    var onTrash: (() -> Void)?

    func requestClean(_ items: [Item]) async {
        self.requests.append(items)
    }

    func trash(_ items: [Item]) async {
        self.trashed.append(items)
        self.onTrash?()
    }

    func kilobytesInTrash(of items: [Item]) -> Int64? {
        items.isEmpty ? nil : self.inTrash
    }

    func putBack(_ items: [Item]) async {
        self.putBacks.append(items)
        self.inTrash = nil
    }
}
