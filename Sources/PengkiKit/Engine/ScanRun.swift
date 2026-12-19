/// One scan as it runs: the context its scanners share, the items in the
/// order they run, and where its events go. The steps every run takes, one
/// item at a time or several, so each sends the same events.
struct ScanRun: Sendable {
    private let context: ScanContext
    /// The items the scan covers, in the order they run.
    let items: [Item]
    private let events: AsyncStream<ScanEvent>.Continuation

    init(context: ScanContext, items: [Item], events: AsyncStream<ScanEvent>.Continuation) {
        self.context = context
        self.items = items
        self.events = events
    }

    /// The groups the config asks the scan to list, in the order they go.
    var listings: [ScanListing] {
        ScanListing.allCases.filter { $0.isIncluded(in: self.context.config) }
    }

    /// Measures one item, sending `started`, its `progress` and `finished`.
    /// Nil, with no `finished`, when the scan was cancelled meanwhile.
    func measure(_ item: Item) async -> ItemResult? {
        self.events.yield(.started(item))
        let result = await self.context.scan(item) { bytes in
            self.events.yield(.progress(item, bytes: bytes))
        }
        guard !Task.isCancelled else {
            return nil
        }

        self.events.yield(.finished(result))
        return result
    }

    /// Sends `done` with what the items hold and what is free on the home
    /// folder's volume.
    func done(kilobytes: Int64) {
        let free = DiskSpace.of(self.context.config.home)?.availableKilobytes ?? 0
        self.events.yield(.done(totalBytes: kilobytes * 1024, freeBytes: free * 1024))
    }

    /// Lists one group, sending its event unless the scan was cancelled meanwhile.
    func list(_ listing: ScanListing) async {
        let event = await listing.scan(in: self.context)
        if !Task.isCancelled {
            self.events.yield(event)
        }
    }
}
