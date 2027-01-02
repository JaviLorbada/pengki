import Foundation
import Observation
import PengkiKit
import SwiftUI

/// What the scan found, one row per item, and the scan that fills them:
/// the one source of truth the window's screens and the menu bar read.
///
/// Only it changes the rows. A clean changes them through the methods under
/// "Cleaning", between `beginCleaning()` and `endCleaning()`. Scanning,
/// cleaning and removing a listing each require the others to be idle.
@MainActor
@Observable
final class ScanModel: ScanResults, Listings, ScanRows, Scanning, ScanStopping, RecordWriting, WholeMacGiving {
    let volumeName: String
    let preferences: Preferences
    /// Rebuilt from the preferences when a scan starts. The shared models
    /// call it; views ask this model instead.
    private(set) var engine: Engine?
    private(set) var startupError: String?
    private(set) var rows: [Item: ScanRow] = [:]
    /// While deleting, how much of each item is gone so far. Apart from the
    /// rows: it changes ten times a second, and only the row being cleaned,
    /// the inspector and the ring show it, so only they redraw.
    private(set) var cleanProgress: [Item: DeleteProgress] = [:]
    private(set) var scanOrder: [Item] = []
    private(set) var isScanning = false
    /// A clean is running; no scan starts until it ends.
    private(set) var isCleaning = false
    /// How many times a clean or a put back has taken the rows.
    private(set) var cleansBegun = 0
    /// A runtime, simulator or worktree is being removed.
    private(set) var isRemovingListing = false
    private(set) var isLoadingExtras = false
    private(set) var isLoadingWorktrees = false
    private(set) var isLoadingAndroid = false
    private(set) var isLoadingAgents = false
    private(set) var lastScan: Date?
    /// When the results on screen came from the last launch's scan.
    private(set) var previousScanDate: Date?
    /// Ticks every half minute so "3 minutes ago" stays true.
    private(set) var now = Date()
    private(set) var diskSpace: DiskSpace?
    /// Installed Xcodes, runtimes, simulators and worktrees.
    private(set) var extras: Extras?
    /// What Android Studio keeps.
    private(set) var android: AndroidReport?
    /// What coding agents and AI tools keep, the largest first.
    private(set) var agents: [AgentTool]?
    private(set) var projectFolders: ProjectFolders?
    private(set) var warnings: [String] = []
    /// How long the last scan took, in seconds since it started: until every
    /// item was measured, and until the extras were listed too.
    private(set) var scanTiming: (items: Double, total: Double)?

    /// What the coordinator hears from a scan: it starts, and the rows are
    /// still the last one's; its items are all measured, or it stopped before
    /// that; everything is in and kept.
    @ObservationIgnored var onStart: (() -> Void)?
    @ObservationIgnored var onItemsMeasured: ((_ stopped: Bool) -> Void)?
    @ObservationIgnored var onFinished: (() -> Void)?
    /// An item is about to be measured again, as something it lists moved.
    @ObservationIgnored var onMeasuringAgain: ((Item) -> Void)?
    /// It was, and its row has what it lists now.
    @ObservationIgnored var onMeasuredAgain: ((Item) -> Void)?

    private let environment: [String: String]
    private let dependencies: Dependencies
    private let store: (any ScanMemoryStore)?
    /// Writes down what each clean and Put Back took.
    let writer: RecordWriter?
    /// What cleans the rows of this scan, made for the first clean.
    @ObservationIgnored private var cleaner: RecordingCleaner?
    @ObservationIgnored private var stopwatch: ScanStopwatch?
    /// Progress that arrived since the screen last showed it.
    @ObservationIgnored private var pendingProgress: [Item: Int64] = [:]
    @ObservationIgnored private var progressFlush: Task<Void, Never>?
    @ObservationIgnored private var diskSpaceMeasure: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    /// What the preferences asked of this launch's last scan.
    @ObservationIgnored private var scanned: ScanConfig?
    /// The number of the scan `scanTask` runs. Only that scan changes this
    /// model: one it replaced has a lower number.
    @ObservationIgnored private var latestScan = 0

    /// - Parameter store: where the last scan is kept for the next launch;
    ///   the home's own file when nil.
    /// - Parameter record: where each clean and Put Back is written down; the
    ///   home's own file when nil.
    init(
        environment: [String: String],
        store: (any ScanMemoryStore)?,
        record: (any CleanedRecording)? = nil,
        preferences: Preferences,
        dependencies: Dependencies,
    ) {
        self.environment = environment
        self.dependencies = dependencies
        self.preferences = preferences
        let setup = EngineSetup(preferences: preferences, environment: environment, dependencies: dependencies)
        let engine = setup.engine
        self.engine = engine
        self.startupError = setup.startupError
        self.store = store ?? engine.map { ScanStore.standard(home: $0.config.home) }
        let record = record ?? engine.map { CleanedFile(home: $0.config.home, clock: dependencies.clock) }
        self.writer = record.map { RecordWriter(record: $0) }
        self.volumeName = (try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeLocalizedNameKey]))?
            .volumeLocalizedName ?? "Macintosh HD"
        self.rows = Dictionary(uniqueKeysWithValues: (engine?.items ?? []).map { ($0, ScanRow(item: $0)) })
        self.scanOrder = engine?.items ?? []
        self.diskSpace = engine?.diskSpace()
        self.restorePreviousScan()
    }

    // MARK: Scanning

    /// A scan someone asked for.
    func scan() {
        self.scan(.interactive)
    }

    /// Scans as `options` say: the coordinator's daily scan is `.daily`, and
    /// keeps its low priority, even once the window is open, until another
    /// scan replaces it.
    func scan(_ options: ScanOptions) {
        guard !self.isScanning, !self.isCleaning, !self.isRemovingListing else {
            return
        }

        // Preferences changed since the last scan apply from this one.
        let setup = EngineSetup(
            preferences: self.preferences,
            environment: self.environment,
            dependencies: self.dependencies,
        )
        (self.engine, self.startupError) = (setup.engine, setup.startupError)
        self.cleaner = nil
        guard let engine else {
            return
        }

        self.scanned = self.preferences.scanConfig(environment: self.environment)
        // First, while the rows still say what was cleaned.
        self.onStart?()

        // What was on screen becomes the dimmed "last scan" until replaced.
        self.rows = Dictionary(uniqueKeysWithValues: engine.items.map { item in
            var row = ScanRow(item: item)
            row.previous = self.rows[item]?.remaining ?? self.rows[item]?.previous
            return (item, row)
        })
        if self.lastScan != nil {
            self.previousScanDate = self.lastScan
        }
        self.scanOrder = engine.items
        self.warnings = []
        self.isScanning = true
        self.isLoadingExtras = engine.config.includeExtras
        self.isLoadingWorktrees = engine.config.includeExtras && engine.config.includeWorktrees
        self.isLoadingAndroid = engine.config.includeAndroid
        self.isLoadingAgents = engine.config.includeAgents
        self.stopwatch = ScanStopwatch(listing: engine.config)
        self.scanTiming = nil

        // The last scan may still be listing: this one lists it all again.
        self.scanTask?.cancel()
        self.latestScan += 1
        let number = self.latestScan
        self.scanTask = Task {
            // Events a replaced scan had already sent still arrive after it's cancelled.
            for await event in engine.scan(options) where number == self.latestScan {
                self.apply(event)
            }
            guard number == self.latestScan else {
                return
            }

            self.flushProgress()
            self.finishScan()
            self.scanTask = nil
        }
    }

    func stopScan() {
        self.scanTask?.cancel()
    }

    /// When this launch's last scan measured every item. Nil when it was stopped
    /// before its listings were in too, or when Settings has changed since what
    /// to look for, or where.
    var lastWholeScan: Date? {
        let isWhole = self.scanTiming != nil || self.scanTask?.isCancelled == false
        let asked = self.preferences.scanConfig(environment: self.environment)
        guard isWhole, let scanned = self.scanned, scanned.skipped == asked.skipped,
              scanned.projectDirectories == asked.projectDirectories
        else {
            return nil
        }

        return self.lastScan
    }

    /// Whether a scan's task is still winding down, even after `isScanning` turned false.
    var isScanTaskRunning: Bool {
        self.scanTask != nil
    }

    /// Stops the scan as the app quits, and returns once the tools it
    /// started have ended: forcing the ones that ignore being asked takes
    /// this process still running.
    func stopForQuit() async {
        self.stopScan()
        await self.dependencies.tools.stopping.ended()
    }

    /// The clock for "3 minutes ago", and the free space for the menu bar.
    func tick(now: Date) {
        self.now = now
        self.measureDiskSpace()
    }

    /// Measures the free space again off the main actor: macOS takes 10 to
    /// 30 ms to answer, two or three frames. The last figure stays until
    /// the new one comes, and a measure started since replaces it.
    private func measureDiskSpace() {
        guard let engine else {
            return
        }

        self.diskSpaceMeasure?.cancel()
        self.diskSpaceMeasure = Task {
            let space = await engine.measureDiskSpace()
            guard !Task.isCancelled, let space else {
                return
            }

            self.diskSpace = space
        }
    }

    private func apply(_ event: ScanEvent) {
        switch event {
        case let .projectFolders(folders):
            self.projectFolders = folders
        case let .started(item):
            withAnimation(Motion.animation(.easeInOut(duration: 0.25))) { self.rows[item]?.state = .measuring }
        case let .progress(item, bytes):
            // Several walks report thousands of times a second; the screen
            // shows the latest count about ten times a second.
            self.pendingProgress[item] = bytes
            if self.progressFlush == nil {
                self.progressFlush = Task {
                    try? await Task.sleep(for: .milliseconds(100))
                    self.flushProgress()
                }
            }
        case let .warning(message):
            // An item measured again can warn of what its scan did.
            self.warnings += self.warnings.contains(message) ? [] : [message]
        case let .finished(result):
            self.pendingProgress[result.item] = nil
            withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
                self.rows[result.item]?.result = result
                self.rows[result.item]?.state = .measured
            }
        case .done:
            self.measureDiskSpace()
            self.lastScan = Date()
            self.now = Date()
            self.previousScanDate = nil
            withAnimation(Motion.animation()) { self.isScanning = false }
            self.onItemsMeasured?(false)
            self.finish(.items)
        case let .extras(found):
            // The worktrees come on their own; until then, the last ones stay.
            withAnimation(Motion.animation()) { self.extras = found.replacing(worktrees: self.extras?.worktrees ?? []) }
            self.isLoadingExtras = false
            self.finish(.extras)
        case let .worktrees(listed):
            withAnimation(Motion.animation()) { self.extras = (self.extras ?? Extras()).replacing(worktrees: listed) }
            self.isLoadingWorktrees = false
            self.finish(.worktrees)
        case let .android(report):
            withAnimation(Motion.animation()) { self.android = report }
            self.isLoadingAndroid = false
            self.finish(.android)
        case let .agents(tools):
            withAnimation(Motion.animation()) { self.agents = tools }
            self.isLoadingAgents = false
            self.finish(.agents)
        }
    }

    private func flushProgress() {
        self.progressFlush = nil
        for (item, bytes) in self.pendingProgress where self.rows[item]?.state == .measuring {
            self.rows[item]?.progressBytes = bytes
        }
        self.pendingProgress = [:]
    }

    /// `phase` is in. Once the items and every listing are: the timing, and
    /// a copy of the results for the next launch.
    private func finish(_ phase: ScanStopwatch.Phase) {
        self.stopwatch = self.stopwatch?.lap(phase)
        guard let timing = self.stopwatch?.timing else {
            return
        }

        self.scanTiming = timing
        self.saveScan()
        self.onFinished?()
    }

    private func finishScan() {
        self.isLoadingExtras = false
        self.isLoadingWorktrees = false
        self.isLoadingAndroid = false
        self.isLoadingAgents = false
        guard self.isScanning else {
            return
        }

        // Stopped before the end: what wasn't reached stays unmeasured.
        withAnimation(Motion.animation()) {
            for item in self.scanOrder where !(self.rows[item]?.wasMeasured ?? false) {
                self.rows[item]?.state = .notMeasured
                self.rows[item]?.progressBytes = 0
            }
            self.isScanning = false
        }
        self.lastScan = Date()
        self.measureDiskSpace()
        self.onItemsMeasured?(true)
    }
}

// MARK: The last scan, for the next launch

extension ScanModel {
    private var savedScan: LastScan? {
        self.engine.flatMap { LastScan(store: self.store, home: $0.policy.homeReal) }
    }

    /// Shows the last launch's scan of this home, dimmed, until this one replaces it.
    private func restorePreviousScan() {
        guard let saved = self.savedScan?.load() else {
            return
        }

        for result in saved.results {
            self.rows[result.item]?.previous = result
        }
        self.extras = saved.extras
        self.android = saved.android
        self.agents = saved.agents
        self.previousScanDate = saved.date
    }

    func saveScan() {
        self.savedScan?.keep(
            self.scanOrder.compactMap { self.rows[$0] },
            date: self.lastScan ?? Date(),
            extras: self.extras,
            android: self.android,
            agents: self.agents,
        )
    }
}

// MARK: Removing a listing

extension ScanModel {
    /// Removes a worktree, takes it off the list and lists the extras again. One
    /// that got another disk stays, and its row says so.
    func removeWorktree(_ worktree: GitWorktree, accepting accepted: WorktreeLoss) async -> WorktreeRemoval {
        var removal = WorktreeRemoval.failed
        await self.removeListing { engine in
            removal = await engine.removeWorktree(worktree, accepting: accepted)
            guard removal.isGone else {
                return false
            }

            let others = self.extras?.worktrees.filter { $0.id != worktree.id } ?? []
            withAnimation(Motion.animation()) { self.extras = self.extras?.replacing(worktrees: others) }
            return true
        }
        if case let .holdsMore(loss) = removal, let worktrees = self.extras?.worktrees {
            self.extras = self.extras?.replacing(worktrees: worktrees.map {
                $0.id == worktree.id ? $0.replacing(mountedDisks: loss.mountedDisks) : $0
            })
        }
        return removal
    }

    /// Lets `remove` work when nothing else has the rows, then measures and
    /// lists again what is `listed`. Whether it removed anything.
    func takeRows(toMeasure listed: ListedInside, _ remove: (Engine) async -> Bool) async -> Bool {
        guard let engine, !self.isScanTaskRunning, !self.isCleaning, !self.isRemovingListing else {
            return false
        }

        self.isRemovingListing = true
        defer { self.isRemovingListing = false }
        guard await remove(engine) else {
            return false
        }

        await self.readAgain(listed, with: engine)
        self.measureDiskSpace()
        return true
    }

    func listExtrasAgain(_ engine: Engine) async {
        self.isLoadingExtras = true
        self.isLoadingWorktrees = engine.config.includeWorktrees
        let fresh = await engine.extras()
        withAnimation(Motion.animation()) { self.extras = fresh }
        self.isLoadingExtras = false
        self.isLoadingWorktrees = false
        self.savedScan?.keep(extras: self.extras)
    }
}

// MARK: Cleaning

/// The rows during a clean: what CleaningModel asks for, between
/// `beginCleaning()` and `endCleaning(warnings:)`.
extension ScanModel {
    /// Hands over the rows and the engine for a clean or a put back, which
    /// writes down what each took, when scanning, cleaning and listing
    /// removal are idle and there is a home.
    func beginCleaning() -> (any Cleaner)? {
        guard let engine, self.canBeginCleaning else {
            return nil
        }

        self.isCleaning = true
        self.cleansBegun += 1
        self.rows = self.rows.mapValues(\.forNextClean)
        self.cleaner = self.cleaner
            ?? self.writer.map { RecordingCleaner(cleaner: engine, writer: $0, clock: self.dependencies.clock) }
        // Without a record, it still cleans.
        return self.cleaner ?? engine
    }

    /// Gives the rows back after a clean, with the free space measured again
    /// and the results kept for the next launch. `warnings` join the scan's.
    func endCleaning(warnings: [String]) {
        self.isCleaning = false
        // Again once it has landed: a view SwiftUI redraws while it lands would miss it.
        self.withMutation(keyPath: \.isCleaning) {}
        self.warnings += warnings
        self.diskChanged()
    }

    /// Something was cleaned or put back: the free space and the kept results follow.
    private func diskChanged() {
        self.measureDiskSpace()
        self.saveScan()
    }

    /// `item`'s row starts cleaning; `kilobytes` is what it will take, when
    /// only parts of it go. In one change, and moving as the end of the item
    /// before it does: SwiftUI draws the window once for both only when
    /// their animations are the same.
    func startCleaning(_ item: Item, kilobytes: Int64? = nil, uncounted: Int64 = 0) {
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.rows[item] = self.rows[item]?.startingClean(of: kilobytes, uncounted: uncounted)
        }
    }

    /// While deleting, how much of `item` is gone so far.
    func cleaningProgress(_ item: Item, _ progress: DeleteProgress) {
        self.cleanProgress[item] = progress
    }

    /// The whole of `item` went: with `outcome` when something was removed,
    /// back to measured when nothing was.
    func finishCleaning(_ item: Item, outcome: CleanOutcome?) {
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.cleanProgress[item] = nil
            self.rows[item] = self.rows[item]?.finishingClean(with: outcome)
        }
    }

    /// Parts of `item` went, `took` in size, and `left` is what remains of it.
    func finishCleaningParts(_ item: Item, left: ItemResult, took: Int64) {
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.cleanProgress[item] = nil
            self.rows[item] = self.rows[item]?.finishingParts(left: left, took: took)
        }
    }

    /// What cleaning `item` moved to the Trash came back.
    func putBack(_ item: Item) {
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.rows[item]?.state = .measured
            self.rows[item]?.outcome = nil
        }
    }

    /// Parts of `item` came back from the Trash, and it is `whole` again.
    func putBackParts(_ item: Item, whole: ItemResult) {
        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            self.rows[item]?.result = whole
        }
    }

    /// Folders cleaned before this scan came back to `item`: only measuring it
    /// again says what is there now, as sizes of two scans don't add up.
    func measureAgain(_ item: Item) async {
        guard let engine, let row = self.rows[item] else {
            return
        }

        self.rows[item] = ScanRow(item: item, previous: row.remaining ?? row.previous)
        for await event in engine.measure(item) {
            self.apply(event)
        }
        await self.cleaner?.measuredAgain(item)
    }
}

// MARK: Without scanning, for tests and screenshots

#if DEBUG
extension ScanModel {
    /// Shows results as if a scan had just measured them.
    func showResults(_ results: [ItemResult]) {
        for result in results {
            self.rows[result.item]?.result = result
            self.rows[result.item]?.state = .measured
        }
        self.lastScan = Date()
    }

    /// Shows these listings as if a scan had just listed them.
    func showListings(extras: Extras?, android: AndroidReport?, agents: [AgentTool]? = nil) {
        self.extras = extras
        self.android = android
        self.agents = agents
    }

    /// Puts the rows back to the moment `measured` items were done.
    func rewindScan(toMeasured measured: Int) {
        for (index, item) in self.scanOrder.enumerated() where index >= measured {
            self.rows[item] = self.rows[item]?.rewound(isMeasuring: index == measured)
        }
        self.isScanning = true
    }
}
#endif
