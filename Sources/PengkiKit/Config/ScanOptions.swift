/// How a scan runs, as opposed to what it looks at.
public struct ScanOptions: Sendable, Equatable {
    /// How many items are measured at the same time.
    public var concurrentItems: Int
    /// How many folders of one item (build folders, DerivedData's parts) are
    /// measured at the same time.
    public var concurrentFolders: Int
    /// The order items start in.
    public var order: [Item]
    /// The priority of the scan's task, which its walks and tools run at too;
    /// nil takes the caller's.
    public var priority: TaskPriority?

    public init(concurrentItems: Int, concurrentFolders: Int, order: [Item], priority: TaskPriority? = nil) {
        self.concurrentItems = max(1, concurrentItems)
        self.concurrentFolders = max(1, concurrentFolders)
        self.order = order
        self.priority = priority
    }

    /// The report's way, one item after another in report order, exactly as
    /// the bash script ran. The command line uses this.
    public static let report = ScanOptions(concurrentItems: 1, concurrentFolders: 1, order: Item.allCases)

    /// For the window: several items at once, the quick ones first so the
    /// ring fills within seconds, then DerivedData and the compilation
    /// caches, often the biggest, so their counts climb from the start.
    /// Installed Xcodes and runtimes are listed alongside.
    public static let interactive = ScanOptions(
        concurrentItems: 4,
        concurrentFolders: 4,
        order: Item.windowOrder,
        priority: .userInitiated,
    )

    /// The app's daily scan: the window's, but no one waits for it, so it
    /// gives way to whatever else the Mac is doing. Background priority is too
    /// low: on a busy Mac, a scan of seconds can take minutes at it.
    public static let daily = ScanOptions(
        concurrentItems: 4,
        concurrentFolders: 4,
        order: Item.windowOrder,
        priority: .utility,
    )

    /// The order the items a scan covers run in: the options' order, with
    /// anything the order leaves out at the end.
    func ordered(_ items: [Item]) -> [Item] {
        let chosen = self.order.filter(items.contains)
        return chosen + items.filter { !chosen.contains($0) }
    }
}

extension Item {
    /// Fixed folders first, then DerivedData and the compilation caches,
    /// which count up as they walk, then what brew reports, which comes only
    /// at its end, then the project folder searches.
    public static let windowOrder: [Item] = [
        .npmCache, .toolCaches, .deviceInstalls, .simulators, .deviceSupport, .swiftpmCache, .sourcePackages,
        .derivedData, .compilationCache, .homebrew, .cocoapodsPods, .cargoBuilds, .nodeModules, .gradleBuilds,
        .xcodeBuilds, .swiftpmBuilds,
    ]
}
