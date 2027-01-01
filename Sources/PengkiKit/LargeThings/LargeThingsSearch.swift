import Synchronization

/// Looks for what is big on the Mac beside what Pengki lists already. It only
/// reads names, sizes and dates, never makes macOS ask for a permission, and
/// says where it couldn't look.
struct LargeThingsSearch: Sendable {
    let places: LargeThingsPlaces
    /// The smallest worth a row.
    let minimumKilobytes: Int64
    /// Whether macOS lets Pengki look everywhere. Without it the search keeps
    /// out of what macOS would ask about.
    let hasFullDiskAccess: Bool

    /// The big things, without the folders `listed` already, resolved, so
    /// nothing counts twice, and without the Trash; nil when the task was
    /// cancelled. Each root's walk has a thread of its own, at the task's
    /// priority.
    func find(besides listed: Set<String>) async -> LargeThings? {
        var things: [LargeThing] = []
        var missed: [MissedFolder] = []
        var hardLinks = HardLinks()
        let choice = LargeThingsChoice(places: self.places)
        for root in self.places.roots {
            let tree = await self.tree(of: root, besides: listed, hardLinks)
            guard !Task.isCancelled else {
                return nil
            }

            hardLinks = tree.hardLinks
            things += tree.root.map(choice.things) ?? []
            missed += tree.hasEnded ? tree.missed : [MissedFolder(path: root, reason: .refused)]
        }
        return LargeThings(
            things: things.sorted { ($1.kilobytes, $0.path) < ($0.kilobytes, $1.path) },
            missed: missed,
        )
    }

    private func tree(of root: String, besides listed: Set<String>, _ hardLinks: HardLinks) async -> SizedTree {
        let tree = Mutex(SizedTree(
            minimumKilobytes: self.minimumKilobytes,
            excluded: listed.union([self.places.trash]),
            places: self.places,
            avoidsGuarded: !self.hasFullDiskAccess,
            hardLinks: hardLinks,
        ))
        let walk = DetachedWalk(root)
        walk.start(with: LocalTree()) { entry in
            tree.withLock { $0.visit(entry) }
        }
        _ = await walk.wait(within: nil)
        return tree.withLock { $0 }
    }
}
