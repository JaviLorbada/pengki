import Foundation
import PengkiKit

/// `ScanModel`'s part for the last scan of a home, kept for the next launch.
/// Only `ScanModel` uses it.
struct LastScan {
    private let store: any ScanMemoryStore
    /// The resolved home folder the scan describes.
    private let home: String

    /// - Returns: nil without a store to keep it in.
    init?(store: (any ScanMemoryStore)?, home: String) {
        guard let store else {
            return nil
        }

        self.store = store
        self.home = home
    }

    func load() -> SavedScan? {
        self.store.load(home: self.home)
    }

    /// Keeps a scan's results, unless it stopped before measuring every row.
    /// Cleaned items are kept as found nothing, since they are gone.
    func keep(_ rows: [ScanRow], date: Date, extras: Extras?, android: AndroidReport?, agents: [AgentTool]?) {
        let results = rows.compactMap { $0.wasMeasured ? $0.remaining : nil }
        guard results.count == rows.count else {
            return
        }

        let scan = SavedScan(
            date: date,
            home: self.home,
            results: results,
            extras: extras,
            android: android,
            agents: agents,
        )
        try? self.store.save(scan)
    }

    /// Keeps the extras, listed again after a removal, with the scan saved.
    /// The rows may not be measured yet, so the rest stays as saved.
    func keep(extras: Extras?) {
        guard var saved = self.load() else {
            return
        }

        saved.extras = extras
        try? self.store.save(saved)
    }

    /// Keeps the Android listing after a folder left it or came back, with the
    /// scan saved, as `keep(extras:)` does.
    func keep(android: AndroidReport) {
        guard var saved = self.load() else {
            return
        }

        saved.android = android
        try? self.store.save(saved)
    }
}
