import PengkiKit

/// What the screens read of a scan: the rows' totals, the facts the status
/// lines are written from, paths as the window shows them, and what a clean
/// asks about folders before it takes them.
extension ScanModel {
    /// The rows' order, totals and weights.
    var tally: Tally {
        Tally(order: self.scanOrder, rows: self.rows, isCleaning: self.isCleaning)
    }

    /// What the status lines are written from.
    var statusFacts: StatusText.Facts {
        let tally = self.tally
        return StatusText.Facts(
            startupError: self.startupError,
            isScanning: self.isScanning,
            measured: tally.measuredCount,
            items: tally.rows.count,
            notMeasured: tally.notMeasuredCount,
            showsPrevious: tally.showsPrevious,
            lastScan: self.lastScan,
            previousScanDate: self.previousScanDate,
            now: self.now,
        )
    }

    /// Whether there is a home to scan.
    var canScan: Bool {
        self.engine != nil
    }

    /// Whether Scan Again or Stop can be used.
    var canScanOrStop: Bool {
        self.engine != nil && !self.isCleaning && !self.isRemovingListing
    }

    /// Whether a clean or a Put Back can start: nothing else has the rows.
    var canBeginCleaning: Bool {
        self.engine != nil && !self.isScanning && !self.isCleaning && !self.isRemovingListing
    }

    /// The home folder scanned.
    var home: String? {
        self.engine?.config.home
    }

    /// What a question before deleting for good adds in a development build,
    /// in the account's own home; nil anywhere else.
    var developmentNote: String? {
        self.engine?.developmentNote
    }

    /// The path rule, which writes paths the way the window shows them.
    var policy: PathPolicy? {
        self.engine?.policy
    }

    /// What looks for the big things beside what a scan lists.
    var wholeMac: (any WholeMac)? {
        self.engine
    }

    func listed(inside path: String) -> ListedInside {
        ListedInside(
            path,
            rows: Array(self.rows.values),
            extras: self.extras,
            android: self.android,
            agents: self.agents,
        )
    }

    /// `path` with the home folder as `~`.
    func tilde(_ path: String) -> String {
        self.engine?.policy.tilde(path) ?? path
    }

    /// What `parts` of `item` take, as this scan measured them.
    func kilobytes(of parts: Set<ItemPart>, in item: Item) -> Int64 {
        guard let result = self.rows[item]?.result else {
            return 0
        }

        return parts.reduce(0) { $0 + result.kilobytes(of: $1) }
    }

    func check(_ folder: UnrecognizedFolder) async -> FolderCheck {
        await self.engine?.check(folder) ?? FolderCheck()
    }

    func programs(in folders: [String]) async -> [String: String] {
        await self.engine?.programs(in: folders) ?? [:]
    }

    /// While deleting `item`, how much of its size is gone so far; 0 otherwise.
    func removedBytes(of item: Item) -> Int64 {
        self.cleanProgress[item]?.countedBytes ?? 0
    }

    /// The same of all that the clean takes, folders that don't count too.
    func removedInAll(of item: Item) -> Int64 {
        self.cleanProgress[item]?.removedBytes ?? 0
    }
}
