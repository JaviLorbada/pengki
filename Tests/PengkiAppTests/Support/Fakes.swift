import Foundation
import Observation
import ServiceManagement
import Synchronization
@testable import PengkiApp

// The kit's clean results have no public initializers: only the kit makes
// them. The fake cleaner makes them as the kit would.
@testable import PengkiKit

// MARK: The models, as the protocols show them

/// What a scan found, as a test sets it: rows, all measured, and the facts
/// the status lines are written from.
@MainActor
@Observable
final class FakeScanResults: ScanResults {
    var tally: Tally
    var statusFacts = StatusText.Facts()
    var isCleaning = false
    var cleansBegun = 0
    var canBeginCleaning = true
    /// What a delete has removed so far, by item.
    var removed: [Item: Int64] = [:]

    var scanOrder: [Item] {
        self.tally.rows.map(\.item)
    }

    init(_ results: [ItemResult] = []) {
        self.tally = Tally(measured: results)
    }

    func removedBytes(of item: Item) -> Int64 {
        self.removed[item] ?? 0
    }

    func removedInAll(of item: Item) -> Int64 {
        self.removed[item] ?? 0
    }

    /// The sample data's home, `/Users/someone`, as `~`.
    func tilde(_ path: String) -> String {
        path.hasPrefix("/Users/someone/") ? "~" + path.dropFirst("/Users/someone".count) : path
    }
}

/// The scan's rows as a test sets them, changed the way `ScanModel` changes
/// them, with a fake cleaner behind them. `cleansBegun` counts the cleans
/// and put backs that took the rows; the cleaner never touches the disk.
/// The flow tests clean for real, on a fake home.
@MainActor
@Observable
final class FakeScanRows: ScanRows {
    var rows: [Item: ScanRow]
    var isScanning = false
    private(set) var isCleaning = false
    var now = Date()
    private(set) var cleansBegun = 0
    private(set) var warnings: [String] = []
    /// Each time a row started cleaning: its item, and what it was to take.
    private(set) var started: [(item: Item, kilobytes: Int64?, uncounted: Int64)] = []
    /// What a delete has removed so far, by item, apart from the rows as in `ScanModel`.
    private(set) var removed: [Item: Int64] = [:]
    /// What the last clean of parts of an item said it took, by item.
    private(set) var took: [Item: Int64] = [:]
    let cleaner: FakeCleaner

    init(_ results: [ItemResult], cleaner: FakeCleaner = FakeCleaner()) {
        self.rows = [Item: ScanRow](measured: results)
        self.cleaner = cleaner
    }

    /// What a search of a folder finds, by path; one not here waits until
    /// it is stopped.
    var repositories: [String: RepositoryFinding] = [:]

    /// The programs at work, by the folder they are in.
    var programs: [String: String] = [:]
    /// Runs while they are looked up.
    var onPrograms: (() -> Void)?

    func programs(in folders: [String]) async -> [String: String] {
        self.onPrograms?()
        return self.programs.filter { folders.contains($0.key) }
    }

    /// How many searches of a folder ended.
    private(set) var searchesEnded = 0

    func check(_ folder: UnrecognizedFolder) async -> FolderCheck {
        defer { self.searchesEnded += 1 }
        while self.repositories[folder.path] == nil, !Task.isCancelled {
            await Task.yield()
        }
        return FolderCheck(repository: self.repositories[folder.path] ?? .unknown, id: nil)
    }

    func beginCleaning() -> (any Cleaner)? {
        guard !self.isScanning, !self.isCleaning else {
            return nil
        }

        self.isCleaning = true
        self.rows = self.rows.mapValues(\.forNextClean)
        self.cleansBegun += 1
        return self.cleaner
    }

    func endCleaning(warnings: [String]) {
        self.isCleaning = false
        self.warnings += warnings
    }

    func startCleaning(_ item: Item, kilobytes: Int64?, uncounted: Int64) {
        self.started.append((item, kilobytes, uncounted))
        self.rows[item] = self.rows[item]?.startingClean(of: kilobytes, uncounted: uncounted)
    }

    func cleaningProgress(_ item: Item, _ progress: DeleteProgress) {
        self.removed[item] = progress.countedBytes
    }

    func finishCleaning(_ item: Item, outcome: CleanOutcome?) {
        self.removed[item] = nil
        self.rows[item] = self.rows[item]?.finishingClean(with: outcome)
    }

    func finishCleaningParts(_ item: Item, left: ItemResult, took: Int64) {
        self.removed[item] = nil
        self.took[item] = took
        self.rows[item] = self.rows[item]?.finishingParts(left: left, took: took)
    }

    func putBack(_ item: Item) {
        self.rows[item]?.state = .measured
        self.rows[item]?.outcome = nil
    }

    func putBackParts(_ item: Item, whole: ItemResult) {
        self.rows[item]?.result = whole
    }

    /// What measuring an item again finds; nothing new for one not here.
    var foundAgain: [Item: ItemResult] = [:]

    func measureAgain(_ item: Item) async {
        guard let result = self.foundAgain[item] ?? self.rows[item]?.result else {
            return
        }

        self.rows[item] = ScanRow(item: item, state: .measured, result: result)
    }

    func tilde(_ path: String) -> String {
        path
    }
}

/// Cleans without touching the disk: each folder it is asked for goes, to a
/// made-up Trash or for good as asked, unless the test lists it in
/// `failing` or `skipping`. Put Back brings back whatever went to the Trash. It records
/// the items it cleaned and how many put backs it was asked for.
final class FakeCleaner: Cleaner, @unchecked Sendable {
    private let state = Mutex<(cleaned: [Item], told: [String: RepositoryFinding], putBacks: Int)>(([], [:], 0))
    private let failing: Set<String>
    private let skipping: Set<String>
    /// The folders that can't come back, as something else did.
    private let strays: Set<String>

    /// Runs while an item is being cleaned.
    private let during: @Sendable (Item) async -> Void

    init(
        failing: Set<String> = [],
        skipping: Set<String> = [],
        strays: Set<String> = [],
        during: @escaping @Sendable (Item) async -> Void = { _ in },
    ) {
        (self.failing, self.skipping, self.strays, self.during) = (failing, skipping, strays, during)
    }

    var cleaned: [Item] {
        self.state.withLock { $0.cleaned }
    }

    /// What each folder Xcode didn't make was cleaned with, by path.
    var told: [String: RepositoryFinding] {
        self.state.withLock { $0.told }
    }

    var putBacks: Int {
        self.state.withLock { $0.putBacks }
    }

    func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome {
        self.state.withLock { $0.cleaned.append(result.item) }
        await self.during(result.item)
        progress?(DeleteProgress(removedBytes: result.kilobytes * 1024, countedBytes: result.kilobytes * 1024))
        return self.removing(result.paths, of: result.item, mode: mode)
    }

    func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> PartsCleanOutcome {
        self.state.withLock { $0.cleaned.append(result.item) }
        var paths: [ItemPart: [String]] = [:]
        for part in parts {
            switch part {
            case let .folder(folder):
                paths[part] = [folder]
            default:
                paths[part] = ["/fake/\(result.item.rawValue)/\(part)"]
            }
        }
        return PartsCleanOutcome(
            outcome: self.removing(paths.values.flatMap(\.self), of: result.item, mode: mode),
            paths: paths,
        )
    }

    func clean(_ folder: UnrecognizedFolder, of result: ItemResult, told: FolderCheck) async -> CleanOutcome {
        self.state.withLock { $0.told[folder.path] = told.repository }
        return self.removing([folder.path], of: result.item, mode: .trash)
    }

    func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome {
        self.state.withLock { $0.putBacks += 1 }
        let trashed = outcome.removed.filter { $0.trashed != nil }.map(\.original)
        return PutBackOutcome(
            restored: trashed.filter { !self.strays.contains($0) },
            failed: trashed.filter(self.strays.contains),
            strays: trashed.filter(self.strays.contains),
        )
    }

    private func removing(_ folders: [String], of item: Item, mode: CleanMode) -> CleanOutcome {
        var outcome = CleanOutcome(item: item, mode: mode)
        for folder in folders {
            if self.failing.contains(folder) {
                outcome.failed.append(folder)
                outcome.warnings.append("Couldn't remove \(folder).")
            } else if self.skipping.contains(folder) {
                outcome.skipped.append(folder)
                outcome.warnings.append("Skipped \(folder).")
            } else {
                outcome.removed.append(.init(original: folder, trashed: mode == .trash ? "/Trash/\(folder)" : nil))
            }
        }
        return outcome
    }
}

/// The scan as Scan Now sees it, as a test sets it. Starting one counts it,
/// and nothing is scanned.
@MainActor
final class FakeScanning: Scanning {
    var isScanning = false
    var canScanOrStop = true
    private(set) var scans = 0
    func scan() { self.scans += 1 }
}

/// Check for Updates… as a test sets it. Checking and installing count
/// themselves, and nothing asks the network.
@MainActor
final class FakeUpdateChecking: UpdateChecking {
    var isAvailable = true
    var canCheck = true
    var waitingUpdate: WaitingUpdate?
    private(set) var checks = 0
    private(set) var installs = 0
    /// Called as a check or an install starts, for a test to see what came
    /// before it.
    var onStart: (() -> Void)?

    func checkForUpdates() {
        self.checks += 1
        self.onStart?()
    }

    func installUpdate() {
        self.installs += 1
        self.onStart?()
    }
}

/// This session's totals, as a test sets them.
@MainActor
final class FakeCleaningTotals: CleaningTotals {
    var trashedThisSession: Int64 = 0
    var deletedThisSession: Int64 = 0
}

/// The screen on show, as a test sets it.
@MainActor
final class FakeNavigation: Navigation {
    var screen: Screen

    init(_ screen: Screen = .overview) {
        self.screen = screen
    }

    func show(_ screen: Screen) {
        self.screen = screen
    }

    func open(_ screen: Screen) {
        self.screen = screen
    }
}

// MARK: macOS, as the app's seams show it

/// Xcode and Simulator as macOS reports them, for the running apps model and
/// the whole app: which run, and whether asking them to quit works.
/// Quitting records what was asked.
final class FakeDeveloperApps: RunningAppsChecking, AppQuitting, @unchecked Sendable {
    private let state: Mutex<(running: Set<DeveloperApp>, quits: Bool, asked: [[DeveloperApp]])>

    init(running: Set<DeveloperApp> = [], quits: Bool = true) {
        self.state = Mutex((running, quits, []))
    }

    var asked: [[DeveloperApp]] {
        self.state.withLock { $0.asked }
    }

    func isRunning(_ app: DeveloperApp) async -> Bool {
        self.state.withLock { $0.running.contains(app) }
    }

    func quit(_ apps: [DeveloperApp]) async -> Bool {
        self.state.withLock { state in
            state.asked.append(apps)
            if state.quits {
                state.running.subtract(apps)
            }
            return state.quits
        }
    }
}

/// Finder's figure for the free space, as the tools read it: what the test
/// last set.
final class FakeFreeSpace: FreeSpaceReading {
    private let bytes: Mutex<Int64>

    init(bytes: Int64) {
        self.bytes = Mutex(bytes)
    }

    func set(_ bytes: Int64) {
        self.bytes.withLock { $0 = bytes }
    }

    func availableBytes(on path: String) async -> Int64? {
        self.bytes.withLock { $0 }
    }
}

/// The Dock as a test sees it: each time the app was put in it, true, or
/// taken out of it, false. The test runner's own icon never changes.
@MainActor
@Observable
final class FakeDockIcon: DockIconShowing {
    private(set) var changes: [Bool] = []
    func setShown(_ shown: Bool) { self.changes.append(shown) }
}

/// The app itself as a test sees it: how often it was brought to the front,
/// whether it was asked to quit, and how often a held quit went ahead. The
/// test runner does none of it.
@MainActor
@Observable
final class FakeActivator: AppActivating {
    private(set) var activations = 0
    private(set) var terminated = false
    private(set) var resumedQuits = 0
    func activate() { self.activations += 1 }
    func terminate() { self.terminated = true }
    func resumeQuit() { self.resumedQuits += 1 }
}

/// The trackpad as a test feels it: how often it ticked. The Mac's own never
/// does.
@MainActor
@Observable
final class FakeTrackpad: TrackpadTicking {
    private(set) var ticks = 0
    func tick() { self.ticks += 1 }
}

/// The active Space as a test changes it. The Mac's own never changes.
@MainActor
final class FakeActiveSpace: ActiveSpaceObserving {
    var onChange: (@MainActor () -> Void)?

    /// Switches to another Space, as Control-arrow would.
    func change() {
        self.onChange?()
    }
}

/// Login Items as a test sets them: the status macOS reports, what
/// registering leaves, and an error for macOS refusing. Registering and
/// unregistering change the status as macOS would, and are kept: true for
/// each register, false for each unregister. Nothing reaches the real
/// Login Items.
@MainActor
final class FakeLoginItem: LoginItemRegistering {
    /// Never registered, macOS reports not found, a bundle or not.
    var status = SMAppService.Status.notFound
    var registeredStatus = SMAppService.Status.enabled
    var refusal: (any Error)?
    private(set) var asked: [Bool] = []
    private(set) var openedLoginItems = 0

    func register() throws {
        self.asked.append(true)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = self.registeredStatus
    }

    func unregister() throws {
        self.asked.append(false)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = .notRegistered
    }

    func openLoginItems() { self.openedLoginItems += 1 }
}

/// The app's own file as a test sets it: a folder in the temp folder for
/// the bundle, whether its folder takes a new name, and errors for a move or
/// a relaunch macOS refuses. Moves are real, inside the temp folder;
/// relaunches are kept, so none opens anything.
@MainActor
final class FakeAppBundle: AppBundleMoving {
    struct Relaunch: Equatable {
        let url: URL
        let arguments: [String]
        let inBackground: Bool
    }

    let url: URL
    var renamable = true
    var moveRefusal: (any Error)?
    var relaunchRefusal: (any Error)?
    private(set) var relaunches: [Relaunch] = []

    /// Makes the bundle's folder at `url`.
    init(url: URL) {
        self.url = url
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func canRename(_: URL) -> Bool { self.renamable }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) }

    func move(_ url: URL, to destination: URL) throws {
        if let moveRefusal = self.moveRefusal {
            throw moveRefusal
        }

        try FileManager.default.moveItem(at: url, to: destination)
    }

    func relaunch(_ url: URL, arguments: [String], inBackground: Bool) throws {
        if let relaunchRefusal = self.relaunchRefusal {
            throw relaunchRefusal
        }

        self.relaunches.append(Relaunch(url: url, arguments: arguments, inBackground: inBackground))
    }
}

/// Keeps what would have been posted.
final class RecordingPoster: NotificationPoster {
    let posted = Mutex<[String]>([])
    func post(title: String, body: String) async { self.posted.withLock { $0.append(title) } }
}

/// Keeps the links it was asked to open, and opens no browser.
@MainActor
final class RecordingLinkOpener: LinkOpening {
    private(set) var opened: [URL] = []
    func open(_ url: URL) { self.opened.append(url) }
}

/// Keeps the paths it was asked to reveal, and opens no Finder window.
@MainActor
final class RecordingFileRevealer: FileRevealing {
    private(set) var revealed: [String] = []
    func reveal(_ path: String) { self.revealed.append(path) }
}

/// Keeps the text it was asked to copy, and leaves the Mac's pasteboard alone.
@MainActor
final class RecordingPasteboard: TextCopying {
    private(set) var copied: [String] = []
    func copy(_ text: String) { self.copied.append(text) }
}

/// Sparkle as a test sets it: what it can do and how it is set, the checks
/// asked of it, the updates its scheduled checks find, and Sparkle's own
/// windows changing its settings. It never asks the network.
@MainActor
final class FakeUpdater: AppUpdating {
    var canCheckForUpdates = true
    var checksAutomatically = false
    var downloadsAutomatically = false
    private(set) var waitingUpdate: WaitingUpdate?
    var canRemindGently: (@MainActor () -> Bool)?
    var onChange: (@MainActor () -> Void)?
    private(set) var checks = 0
    private(set) var installs = 0

    func checkForUpdates() {
        self.checks += 1
    }

    func installUpdate() {
        self.installs += 1
    }

    /// A check starts or ends, and Check for Updates… follows.
    func setCanCheck(_ canCheck: Bool) {
        self.canCheckForUpdates = canCheck
        self.onChange?()
    }

    /// The answer to Sparkle's question on the second launch, or to its
    /// update window's checkbox.
    func answer(checks: Bool, downloads: Bool) {
        self.checksAutomatically = checks
        self.downloadsAutomatically = downloads
        self.onChange?()
    }

    /// A scheduled check finds an update that waits for the person, Sparkle
    /// downloads it, or they look at it.
    func setWaitingUpdate(_ update: WaitingUpdate?) {
        self.waitingUpdate = update
        self.onChange?()
    }
}
