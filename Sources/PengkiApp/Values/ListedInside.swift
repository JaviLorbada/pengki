import PengkiKit

/// What Pengki lists inside a folder: a move of the folder takes it along, so
/// it is measured and listed again after one.
struct ListedInside: Equatable {
    let items: Set<Item>
    /// Whether an Xcode or a worktree is in it.
    let hasExtras: Bool

    init(items: Set<Item> = [], hasExtras: Bool = false) {
        self.items = items
        self.hasExtras = hasExtras
    }

    /// - Parameter path: the folder, resolved.
    init(_ path: String, rows: [ScanRow], extras: Extras?) {
        let isInside = { (listed: String) in listed == path || listed.hasPrefix("\(path)/") }
        let found = rows.filter { row in
            guard let result = row.shownResult else {
                return false
            }

            let others = (result.kept ?? []).map(\.path) + (result.uncounted ?? []).map(\.path)
                + (result.unrecognized ?? []).map(\.path)
            return (result.paths + others).contains(where: isInside)
        }
        let listed = (extras?.xcodes.map(\.path) ?? []) + (extras?.worktrees.map(\.path) ?? [])
        self.init(items: Set(found.map(\.item)), hasExtras: listed.contains(where: isInside))
    }
}
