public import Foundation

/// Scans and cleans one home folder with one set of tools.
public struct Engine: Sendable {
    public let config: ScanConfig
    public let dependencies: Dependencies
    public let policy: PathPolicy
    public var measurer: SizeMeasurer
    /// What a question before deleting for good adds in this home: that a
    /// development build asks, in the account's own. Nil anywhere else. The
    /// engine refuses nothing for it; whoever asks says it.
    public let developmentNote: String?
    let signposts = Signposts()

    public var tools: Tools {
        self.dependencies.tools
    }

    var disks: MountedDisks {
        MountedDisks(reader: self.dependencies.mounts)
    }

    /// Runs preflight: not root, and `config.home` must be a usable home folder.
    public init(
        config: ScanConfig,
        dependencies: Dependencies,
        measurer: SizeMeasurer = SizeMeasurer(),
        effectiveUserID: uid_t = geteuid(),
    ) throws(PreflightError) {
        self.config = config
        self.dependencies = dependencies
        self.policy = try PathPolicy.preflight(home: config.home, effectiveUserID: effectiveUserID)
        self.measurer = measurer
        self.developmentNote = dependencies.protectedHome.note(for: config.home)
    }

    /// With the real disk and clock and these tools; what most tests use.
    init(
        config: ScanConfig,
        tools: Tools,
        measurer: SizeMeasurer = SizeMeasurer(),
        effectiveUserID: uid_t = geteuid(),
    ) throws(PreflightError) {
        try self.init(
            config: config,
            dependencies: Dependencies(tools: tools),
            measurer: measurer,
            effectiveUserID: effectiveUserID,
        )
    }

    /// The items a scan covers, in report order.
    public var items: [Item] {
        Item.allCases.filter { !self.config.skipped.contains($0) }
    }

    /// The developer apps that are running and would have to quit before the
    /// Xcode items can be cleaned. Empty when those items are all skipped.
    public func runningAppsBlockingClean() async -> [DeveloperApp] {
        guard !self.config.skipsEverythingXcodeUses else {
            return []
        }

        var running: [DeveloperApp] = []
        for app in DeveloperApp.allCases where await self.tools.runningApps.isRunning(app) {
            running.append(app)
        }
        return running
    }

    /// Scans every item that isn't skipped, then the extras when asked.
    /// Cancelling the consuming task stops the scan.
    ///
    /// With `.report`, the default, items go one at a time in report order and
    /// events arrive as `ScanEvent` describes. With more concurrency, several
    /// items are `started` before others `finish`, and the extras, worktrees
    /// and Android Studio's listing are listed alongside the items.
    public func scan(_ options: ScanOptions = .report) -> AsyncStream<ScanEvent> {
        AsyncStream { continuation in
            let task = Task(priority: options.priority) {
                let interval = self.signposts.scan(options)
                let run = self.startRun(options, events: continuation)
                if options.concurrentItems > 1 {
                    await ConcurrentScan(run: run, atOnce: options.concurrentItems).scan()
                } else {
                    await SerialScan(run: run).scan()
                }
                interval.end()
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Measures one item again, as a scan does, and tells nothing else: the
    /// scan before said what it warns of. For a row whose folders changed.
    public func measure(_ item: Item, _ options: ScanOptions = .interactive) -> AsyncStream<ScanEvent> {
        AsyncStream { continuation in
            let task = Task(priority: options.priority) {
                let context = self.listingContext(concurrentFolders: options.concurrentFolders)
                _ = await ScanRun(context: context, items: [item], events: continuation).measure(item)
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Sends the project folders the scan searches, and returns the run
    /// that scans them.
    private func startRun(_ options: ScanOptions, events: AsyncStream<ScanEvent>.Continuation) -> ScanRun {
        let folders = self.policy.projectFolders(self.config.projectDirectories)
        events.yield(.projectFolders(folders))
        let context = ScanContext(
            config: self.config,
            policy: self.policy,
            dependencies: self.dependencies,
            roots: folders.roots,
            measurer: self.measurer,
            concurrentFolders: options.concurrentFolders,
            warn: { events.yield(.warning($0)) },
        )
        return ScanRun(context: context, items: options.ordered(self.items), events: events)
    }

    /// Free space on the home folder's volume, with what Finder counts as
    /// available beside `df`'s figure. macOS takes 10 to 30 ms to give
    /// Finder's, so the app reads it this way only before it draws anything.
    public func diskSpace() -> DiskSpace? {
        DiskSpace.of(self.config.home, includingPurgeable: true)
    }

    /// `diskSpace()` again, off the caller's actor, so a window goes on
    /// drawing while macOS answers. Finder's figure comes from the tools,
    /// as `freeBytes()` takes it.
    @concurrent
    public func measureDiskSpace() async -> DiskSpace? {
        let finderBytes = await self.tools.freeSpace.availableBytes(on: self.config.home)
        return DiskSpace.of(self.config.home)?.including(finderBytes: finderBytes)
    }

    /// Bytes free on the home folder's volume as Finder shows them, or as
    /// `df` does when that figure can't be read; nil when neither can.
    func availableBytes() async -> Int64? {
        if let bytes = await self.tools.freeSpace.availableBytes(on: self.config.home) {
            return bytes
        }
        return DiskSpace.of(self.config.home).map { $0.availableKilobytes * 1024 }
    }

    /// `availableBytes()` as the text report prints it: 0 when nothing says.
    public func freeBytes() async -> Int64 {
        await self.availableBytes() ?? 0
    }

    /// Lists installed Xcodes, simulator runtimes and, when the config asks,
    /// worktrees again, without scanning the items.
    public func extras() async -> Extras {
        let context = self.listingContext()
        var extras = await ExtrasScanner().scan(in: context)
        if self.config.includeWorktrees {
            extras.worktrees = await WorktreeScanner().scan(in: context)
        }
        return extras
    }

    /// Lists what Android Studio keeps, without scanning the items.
    public func android() async -> AndroidReport {
        await AndroidScanner().scan(in: self.listingContext())
    }

    private func listingContext(concurrentFolders: Int = 1) -> ScanContext {
        ScanContext(
            config: self.config,
            policy: self.policy,
            dependencies: self.dependencies,
            roots: self.policy.projectFolders(self.config.projectDirectories).roots,
            measurer: self.measurer,
            concurrentFolders: concurrentFolders,
            warn: { _ in },
        )
    }

    /// Removes a simulator runtime with `xcrun simctl runtime delete <id>`,
    /// the command the report shows. A scan never calls this; only an explicit
    /// request does. IDs that simctl could read as an option are refused.
    public func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool {
        guard !runtime.id.isEmpty, !runtime.id.hasPrefix("-") else {
            return false
        }

        return await self.tools.simctl.deleteRuntime(runtime.id)
    }

    /// Deletes or erases one simulator after simctl confirms it is still shut
    /// down in its device set.
    public func perform(_ action: Simulator.Action, on simulator: Simulator) async -> Bool {
        let simctl = self.tools.simctl
        let set = simulator.deviceSet
        guard let udid = UUID(uuidString: simulator.id),
              let data = await simctl.devicesJSON(in: set),
              SimctlDeviceSets([set: SimctlDeviceList(data)])
                  .simulators(now: self.dependencies.clock.now())
                  .first(where: { $0.id == simulator.id })?
                  .isShutdown == true
        else {
            return false
        }

        return await simctl.perform(action, on: udid, in: set)
    }

    /// Deletes or erases each simulator in turn, as on one, so a booted one
    /// stays. How many simctl did.
    public func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Int {
        var done = 0
        for simulator in simulators where await self.perform(action, on: simulator) {
            done += 1
        }
        return done
    }

    /// Removes a git worktree with `git worktree remove`, never forced, the
    /// command the report shows. A scan never calls this; only an explicit
    /// request does. Right before, it checks again what the listing said, and
    /// that no other disk is mounted in it, which git would empty. Git keeps
    /// the branch.
    public func removeWorktree(_ worktree: GitWorktree) async -> WorktreeRemoval {
        guard let real = self.policy.safePath(worktree.path) else {
            return .failed
        }

        let entry = await self.removableEntry(of: worktree, at: real)
        // Last, as close as it gets to the folder going. It is the answer even
        // when git would refuse, since only here is running git by hand unsafe.
        let disks = try? self.disks.disks(in: real)
        guard disks == [] else {
            return .holdsDisks(disks)
        }
        guard let entry else {
            return .failed
        }

        // The path as git lists it, which is how git finds the worktree.
        return await self.tools.git.removeWorktree(entry.path, from: worktree.repository) ? .removed : .failed
    }

    /// The worktree as git lists it, if it still has nothing to lose: both
    /// folders are inside the home folder and not symlinks, git lists `real` as
    /// a worktree of that repository and not as locked, it has no changes, and a
    /// branch holds every commit in it.
    private func removableEntry(of worktree: GitWorktree, at real: String) async -> GitWorktreeList.Entry? {
        let git = self.tools.git
        guard self.policy.safePath(worktree.repository) != nil,
              let listing = await git.worktreeList(in: worktree.repository),
              let entry = GitWorktreeList(listing)
                  .linkedWorktrees
                  .first(where: { FileSystem.physicalDirectory($0.path)?.bytesEqual(real) ?? false }),
              !entry.isLocked, !entry.isPrunable,
              let status = await git.status(in: entry.path), GitStatus(status).losesNothing
        else {
            return nil
        }

        if entry.branch == nil {
            guard let refs = await git.refsContainingHead(in: entry.path), !refs.isEmpty else {
                return nil
            }
        }
        return entry
    }
}
