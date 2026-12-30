import PengkiKit
@testable import PengkiApp

/// A clean as the menu bar panel asks for it. It records what was asked, and
/// nothing is cleaned.
@MainActor
final class FakePanelCleaning: PanelCleaning {
    var canAsk = true
    private(set) var requests: [[Item]] = []

    func requestClean(_ items: [Item]) async {
        self.requests.append(items)
    }
}
