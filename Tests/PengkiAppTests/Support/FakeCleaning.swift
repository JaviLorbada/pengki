import PengkiKit
@testable import PengkiApp

/// A clean as the overview asks for it. Asking and putting back record what
/// was asked, and nothing is cleaned.
@MainActor
final class FakeCleaning: Cleaning {
    private(set) var requests: [[Item]] = []
    private(set) var partsRequests: [Item] = []
    private(set) var putBacks: [Item] = []
    /// What was cleaned before the last scan, by item, the last first.
    var earlier: [Item: [EarlierClean]] = [:]
    /// The ids of the earlier cleans asked to come back.
    private(set) var earlierPutBacks: [Int] = []

    /// The items of `earlier`, the last cleaned first.
    var earlierCleanedItems: [Item] = []

    func earlierCleans(of item: Item) -> [EarlierClean] {
        self.earlier[item] ?? []
    }

    func putBack(_ clean: EarlierClean, of item: Item) async {
        self.earlierPutBacks.append(clean.id)
    }

    func requestClean(_ items: [Item]) async {
        self.requests.append(items)
    }

    func requestCleanParts(of item: Item) async {
        self.partsRequests.append(item)
    }

    func putBack(_ item: Item) async {
        self.putBacks.append(item)
    }
}
