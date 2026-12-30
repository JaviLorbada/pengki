import Observation
import PengkiKit

/// `CleaningModel`'s part for what was cleaned before the last scan: it keeps
/// that until it is back, or until the app quits. Only `CleaningModel` uses it.
@MainActor
@Observable
final class EarlierCleans {
    /// Each item's, the last cleaned last.
    private var cleans: [Item: [EarlierClean]] = [:]
    /// What a Put Back couldn't bring back, before the last scan or since.
    private var tried: Set<CleanOutcome.Removed> = []
    /// The items cleaned since the app opened, the last cleaned last.
    private var order: [Item] = []
    @ObservationIgnored private var lastID = 0
    private let scan: any ScanRows

    init(scan: any ScanRows) {
        self.scan = scan
    }

    /// The items with something to offer, the last cleaned first.
    var items: [Item] {
        self.order.reversed().filter { !self.offered(of: $0).isEmpty }
    }

    /// `item` is being cleaned, after every other so far.
    func cleaning(_ item: Item) {
        self.order.removeAll { $0 == item }
        self.order.append(item)
    }

    /// Keeps what was cleaned of `item` since it was measured, before its row
    /// is replaced: `parts` and `folders` went before the whole of it did.
    func keep(_ item: Item, parts: PartsClean?, folders: UnrecognizedClean?) {
        guard let row = self.scan.rows[item] else {
            return
        }

        self.lastID += 3
        let kept = [
            folders.map { EarlierClean($0, id: self.lastID - 2) },
            parts.flatMap { EarlierClean($0, id: self.lastID - 1) },
            EarlierClean(row, id: self.lastID),
        ]
        self.cleans[item, default: []] += kept.compactMap(\.self)
    }

    /// Those of `item` to offer, the last cleaned first. One whose folder was
    /// inside another that went later, since the last scan too, waits until
    /// that one is back, or couldn't come.
    func offered(of item: Item) -> [EarlierClean] {
        let cleans = self.cleans[item] ?? []
        let since = self.scan.rows[item].flatMap { EarlierClean($0, id: self.lastID + 1) }
        let all = cleans + [since].compactMap(\.self)
        return cleans.reversed().filter { clean in
            !all.contains { $0.id > clean.id && $0.holds(clean, tried: self.tried) }
        }
    }

    /// `putBack` was tried with `outcomes`: what couldn't come back no longer
    /// holds up the folders that were inside it.
    func tried(_ outcomes: [CleanOutcome], _ putBack: PutBackOutcome) {
        let removed = Set(outcomes.flatMap(\.removed))
        self.tried.subtract(removed)
        self.tried.formUnion(removed.filter { putBack.failed.contains($0.original) })
    }

    /// Moves `clean`'s folders back where they were, each only where nothing
    /// stands. What couldn't come can be tried again while it's in the Trash.
    /// Once some did, `setApart` keeps what was cleaned since the scan, and
    /// the item is measured again. Nil when a scan or a clean has the rows.
    func putBack(_ clean: EarlierClean, of item: Item, setApart: () -> Void) async -> PutBackOutcome? {
        guard let cleaner = self.scan.beginCleaning() else {
            return nil
        }

        var result = PutBackOutcome()
        for outcome in clean.outcomes {
            result = await result.adding(cleaner.putBack(outcome))
        }
        self.tried(clean.outcomes, result)
        self.cleans[item] = self.cleans[item]?.compactMap { $0.id == clean.id ? $0.left(after: result) : $0 }
        if !result.restored.isEmpty {
            setApart()
            await self.scan.measureAgain(item)
        }
        self.scan.endCleaning(warnings: [])
        return result
    }
}
