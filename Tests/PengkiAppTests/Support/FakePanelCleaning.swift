import PengkiKit
@testable import PengkiApp

/// A clean as the menu bar panel asks for it. It records what was asked, and
/// nothing is cleaned.
@MainActor
final class FakePanelCleaning: PanelCleaning {
    var canAsk = true
    private(set) var requests: [[Item]] = []
    private(set) var putBacks: [[Item]] = []
    /// How much of whatever it is asked about is in the Trash.
    var inTrash: Int64?

    func requestClean(_ items: [Item]) async {
        self.requests.append(items)
    }

    func kilobytesInTrash(of items: [Item]) -> Int64? {
        items.isEmpty ? nil : self.inTrash
    }

    func putBack(_ items: [Item]) async {
        self.putBacks.append(items)
        self.inTrash = nil
    }
}
