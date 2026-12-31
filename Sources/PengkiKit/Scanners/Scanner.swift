import Synchronization

/// What every scanner gets to work with.
public struct ScanContext: Sendable {
    public let config: ScanConfig
    public let policy: PathPolicy
    public let dependencies: Dependencies
    public var tools: Tools {
        self.dependencies.tools
    }

    var files: any FileSystemAccess {
        self.dependencies.files
    }

    var clock: any WallClock {
        self.dependencies.clock
    }

    let projects: ProjectSearch
    /// What git says of the worktrees of the repositories `projects` finds.
    let linkedWorktrees = SharedAnswer<LinkedWorktrees>()
    private let worktrees = SharedAnswer<WorktreeSearch?>()
    let measurer: SizeMeasurer
    /// Folders of one item measured at the same time; 1 measures them in
    /// order on the scanning task, as the report always has.
    let concurrentFolders: Int
    let warn: @Sendable (String) -> Void
    let signposts = Signposts()

    /// - Parameter roots: The project folders to search, resolved.
    init(
        config: ScanConfig,
        policy: PathPolicy,
        dependencies: Dependencies,
        roots: [String],
        measurer: SizeMeasurer,
        concurrentFolders: Int = 1,
        warn: @escaping @Sendable (String) -> Void,
    ) {
        self.config = config
        self.policy = policy
        self.dependencies = dependencies
        self.projects = ProjectSearch(
            roots: roots,
            config: config,
            policy: policy,
            walker: dependencies.walker,
            warn: warn,
        )
        self.measurer = measurer
        self.concurrentFolders = concurrentFolders
        self.warn = warn
    }

    /// The search through the worktrees outside the project folders, started
    /// once a scan; nil when there are none, or the config leaves them out.
    func worktreeSearch() async -> WorktreeSearch? {
        guard self.config.searchesWorktrees else {
            return nil
        }

        return await self.worktrees.value {
            await WorktreeSearch(WorktreeScanner().linked(in: self), in: self)
        }
    }

    /// Finds and measures one item's folders with its scanner.
    func scan(_ item: Item, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        let interval = self.signposts.item(item)
        let result = await Scanners.scanner(for: item).scan(in: self, progress: progress)
        interval.end(kilobytes: result.kilobytes)
        return result
    }

    /// Measures each path, reporting the running total of all of them in
    /// bytes. The results come back in the order of `paths`. With a `search`,
    /// a path holding a git repository or an archive names it, and the total
    /// leaves the path out.
    func measure(
        _ paths: [String],
        search: RepositorySearch? = nil,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> [Measurement] {
        let (listed, listing) = AsyncStream.makeStream(of: String.self)
        for path in paths {
            listing.yield(path)
        }
        listing.finish()
        let atOnce = min(self.concurrentFolders, paths.count)
        return await self.measure(listed, atOnce: atOnce, search: search, progress: progress).map(\.measurement)
    }

    /// `measure` for paths still being found: each is measured as soon as
    /// `paths` hands it over. The results come back in the order the paths
    /// came, each with its path.
    func measure(
        _ paths: AsyncStream<String>,
        search: RepositorySearch? = nil,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> [(path: String, measurement: Measurement)] {
        await self.measure(paths, atOnce: self.concurrentFolders, search: search, progress: progress)
    }

    /// Up to `atOnce` walks at the same time; with 1 or fewer, one after
    /// another on the scanning task.
    private func measure(
        _ paths: AsyncStream<String>,
        atOnce: Int,
        search: RepositorySearch?,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> [(path: String, measurement: Measurement)] {
        if atOnce <= 1 {
            var results: [(path: String, measurement: Measurement)] = []
            var done: Int64 = 0
            for await path in paths {
                if Task.isCancelled {
                    break
                }
                let base = done * 1024
                let measured = self.measurer.measure(path, search: search) { progress(base + $0) }
                done += measured.isKept ? 0 : measured.kilobytes
                results.append((path, measured))
            }
            return results
        }
        let running = Mutex<[Int64]>([])
        return await withTaskGroup(of: (Int, String, Measurement).self) { group in
            var results: [(Int, String, Measurement)] = []
            var started = 0
            for await path in paths {
                if started - results.count >= atOnce, let measured = await group.next() {
                    results.append(measured)
                }
                if Task.isCancelled {
                    break
                }
                let index = started
                started += 1
                running.withLock { $0.append(0) }
                group.addTask {
                    let measured = await measurer.measureOffPool(path, search: search) { bytes in
                        progress(running.withLock { $0[index] = bytes; return $0.reduce(0, +) })
                    }
                    return (index, path, measured)
                }
            }
            for await measured in group {
                results.append(measured)
            }
            return results.sorted { $0.0 < $1.0 }.map { ($0.1, $0.2) }
        }
    }

    var home: String {
        self.config.home
    }

    /// Whether no other disk is mounted in `folder`, resolved. Warns when one
    /// is, or when that can't be told, since the folder then stays.
    func holdsNoDisk(_ folder: String) -> Bool {
        guard self.config.keepsFoldersWithDisks,
              let warning = MountedDisks(reader: self.dependencies.mounts).reasonToKeep(folder, policy: self.policy)
        else {
            return true
        }

        self.warn(warning)
        return false
    }

    /// The resolved form of each path that passes the policy.
    func existing(_ paths: [String]) -> [String] {
        paths.compactMap(self.policy.safePath)
    }
}

/// One type per item. A scanner lists the folders its item would delete and
/// measures them.
public protocol Scanner: Sendable {
    var item: Item { get }
    /// The dim line under the item's row.
    func location(in context: ScanContext) async -> String
    /// Paths the item would delete, each already through the path policy.
    func collect(in context: ScanContext) async -> [String]
    /// Lists and measures. The default sums `du -sk` over what `collect`
    /// lists, less the folders with another disk mounted in them.
    func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult
}

extension Scanner {
    public func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        let listed = await collect(in: context).sortedUniqueBytewise()
        // simctl deletes simulators itself, so leaving one out would only hide it.
        let paths = self.item == .simulators ? listed : listed.filter(context.holdsNoDisk)
        return await self.result(paths, measured: context.measure(paths, progress: progress), in: context)
    }

    /// The item's result for `paths`, measured in the same order. Its size
    /// isn't known when `mayMissFolders`: there may be more than `paths`.
    func result(
        _ paths: [String],
        measured: [Measurement],
        mayMissFolders: Bool = false,
        kept: [KeptFolder]? = nil,
        unrecognized: [UnrecognizedFolder]? = nil,
        worktrees: [String: String]? = nil,
        in context: ScanContext,
    ) async -> ItemResult {
        let kilobytes = measured.reduce(0) { $0 + $1.kilobytes }
        let known = !mayMissFolders && measured.allSatisfy(\.readable)
        let changes = zip(paths, measured).compactMap { path, measurement in
            measurement.lastModified.map { (path, $0) }
        }
        return await ItemResult(
            item: item,
            paths: paths,
            kilobytes: kilobytes,
            location: location(in: context),
            sizeKnown: known,
            folderKilobytes: Dictionary(uniqueKeysWithValues: zip(paths, measured.map(\.kilobytes))),
            kept: kept,
            unrecognized: unrecognized,
            worktrees: worktrees,
            lastModified: changes.map(\.1).max(),
            folderLastModified: Dictionary(uniqueKeysWithValues: changes),
        )
    }
}

/// The counterpart of `Scanner` for groups the app lists without cleaning
/// them yet. Same contract: paths come through the path policy and are
/// measured with the context's measurer, so a clean step can take them
/// later. Its result is a listing rather than an item's result, and no item
/// id stands for it, so the command line's items, `--skip` and report stay
/// as they are.
public protocol ListingScanner: Sendable {
    associatedtype Listing: Sendable
    func scan(in context: ScanContext) async -> Listing
}

public enum Scanners {
    /// One scanner per item, in report order.
    public static let all: [any Scanner] = [
        DerivedDataScanner(),
        CompilationCacheScanner(),
        SimulatorsScanner(),
        FixedFoldersScanner.deviceInstalls,
        DeviceSupportScanner(),
        PackageCacheScanner(folders: FixedFoldersScanner.swiftpmCache),
        PackageCacheScanner(folders: SourcePackagesScanner()),
        ProjectBuildScanner.swiftpm,
        ProjectBuildScanner.xcode,
        ProjectBuildScanner.gradle,
        ProjectBuildScanner.cocoapods,
        ProjectBuildScanner.cargo,
        ProjectBuildScanner.nodeModules,
        FixedFoldersScanner.npmCache,
        HomebrewScanner(),
        FixedFoldersScanner.toolCaches,
    ]

    public static func scanner(for item: Item) -> any Scanner {
        guard let scanner = self.all.first(where: { $0.item == item }) else {
            preconditionFailure("every item has a scanner, but \(item) has none")
        }

        return scanner
    }
}
