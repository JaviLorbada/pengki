import PengkiKit
import SwiftUI

/// The top of the app: builds the dependencies, the shared models and the
/// view models, and wires what one model's events set off in the others.
///
/// - A scan starting clears the marks, and sets what is in the Trash apart
///   from the new rows, still to put back.
/// - A scan's items all measured tick the biggest and, unless it was
///   stopped, select the first.
/// - A scan finished checks DerivedData's growth and may notify.
/// - One of the biggest things opened is selected on its own screen.
/// - Launching finished renames a copy still called DevSweep.app and quits
///   for the renamed one; otherwise it brings the app to the front, unless
///   macOS opened it, or the copy it stands in for, at login.
/// - A change of the active Space closes the menu bar panel, as it does a
///   menu.
/// - Quitting during a scan stops it, and goes ahead once its tools have
///   ended, two seconds at most.
/// - Every half minute: the clock, the free space, and the daily scan.
///
/// It is the one place that names the models' classes: they take each other
/// through the protocols in `Protocols`, and it hands each the real one.
/// Views never see it; the scenes put its models in the environment with
/// `environment(models:)`.
@MainActor
final class AppCoordinator {
    let preferences: Preferences
    let scan: ScanModel
    let marks: MarksModel
    let runningApps: RunningAppsModel
    let cleaning: CleaningModel
    let updates: UpdatesModel
    let dock: DockModel
    let window: WindowViewModel
    let overview: OverviewViewModel
    let ringBites: RingBitesViewModel
    let keptFolders: KeptFoldersViewModel
    let unrecognizedFolders: UnrecognizedFoldersViewModel
    let xcodes: XcodesViewModel
    let runtimes: RuntimesViewModel
    let simulators: SimulatorsViewModel
    let worktrees: WorktreesViewModel
    let android: AndroidViewModel
    let agents: AgentsViewModel
    let biggestThings: BiggestThingsViewModel
    let menuBar: MenuBarViewModel
    let settings: SettingsViewModel
    let tool: CommandLineToolViewModel
    /// Opens the Help menu's pages in the browser.
    let links: any LinkOpening
    private let notifier: any NotificationPoster
    private let activator: any AppActivating
    private let rename: AppRenameModel
    private let launch = LaunchObserver()
    private let spaces: any ActiveSpaceObserving
    /// The quit a scan holds back: the scan stopping, then the quit going
    /// ahead. There is only ever one.
    private(set) var quitting: Task<Void, Never>?

    /// Whether the window opens as the app launches, for its scene: not in
    /// a renamed copy opened in place of a launch at login, where SwiftUI
    /// can't tell, until launching has finished.
    var opensWindowAtLaunch: Bool {
        !self.rename.keepsWindowClosed
    }

    /// Everything is live unless a test says otherwise.
    /// - Parameters:
    ///   - store: where the last scan is kept; the home's own file when nil.
    ///   - updater: Sparkle, which the app hands in when its build has a
    ///     feed; none when nil, so a test never checks for updates.
    ///   - dependencies: the kit's side effects; `Dependencies.live` when nil.
    ///   - quitter: quits Xcode and Simulator; as choosing Quit would when nil.
    ///   - links: opens the Help menu's pages; the default browser when nil.
    ///   - finder: reveals a folder in Finder, for the inspectors and the
    ///     rows that offer it; the workspace when nil.
    ///   - pasteboard: takes a folder's path, for the inspector's Copy Path;
    ///     the general pasteboard when nil.
    ///   - dockIcon: puts the app in the Dock or takes it out; the
    ///     activation policy when nil.
    ///   - activator: brings the app to the front and quits it, for the
    ///     menu bar panel, and lets a quit it held back go ahead;
    ///     `NSApplication` when nil.
    ///   - loginItem: opens the app at login, for Settings; Service
    ///     Management when nil.
    ///   - toolLink: links the command line tool into `~/.local/bin`, for
    ///     Settings; the home's own folder when nil.
    ///   - skillLinks: finds the coding agents and links the skill into
    ///     their skills folders, for Settings; the home's own when nil.
    ///   - bundle: the app's own file, which launching renames from its
    ///     name before the rename; this copy's bundle when nil.
    ///   - spaces: says when the active Space changes, for the menu bar
    ///     panel; the workspace when nil.
    ///   - trackpad: ticks as the ring's bites go in; the Force Touch
    ///     trackpad when nil.
    ///   - crunch: plays as they do, once Settings turns it on; macOS's
    ///     sound effects when nil.
    ///   - arguments: the ones the app was opened with.
    init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        store: (any ScanMemoryStore)? = nil,
        preferences: Preferences? = nil,
        notifier: any NotificationPoster = UserNotificationPoster(),
        updater: (any AppUpdating)? = nil,
        dependencies: Dependencies? = nil,
        quitter: (any AppQuitting)? = nil,
        links: (any LinkOpening)? = nil,
        finder: (any FileRevealing)? = nil,
        pasteboard: (any TextCopying)? = nil,
        dockIcon: (any DockIconShowing)? = nil,
        activator: (any AppActivating)? = nil,
        loginItem: (any LoginItemRegistering)? = nil,
        toolLink: (any AppLinking)? = nil,
        skillLinks: (any SkillLinking)? = nil,
        bundle: (any AppBundleMoving)? = nil,
        spaces: (any ActiveSpaceObserving)? = nil,
        trackpad: (any TrackpadTicking)? = nil,
        crunch: (any CrunchPlaying)? = nil,
        arguments: [String] = ProcessInfo.processInfo.arguments,
    ) {
        let preferences = preferences ?? Preferences()
        self.preferences = preferences
        self.notifier = notifier
        self.links = links ?? WorkspaceLinkOpener()
        let workspaceApps = WorkspaceRunningApps()
        let environment = LaunchEnvironment(environment).variables
        let dependencies = dependencies ?? Dependencies(app: environment, runningApps: workspaceApps)

        // The shared models, each on the ones it needs.
        let scan = ScanModel(
            environment: environment,
            store: store,
            preferences: preferences,
            dependencies: dependencies,
        )
        let marks = MarksModel(scan: scan)
        let runningApps = RunningAppsModel(
            checker: dependencies.tools.runningApps,
            quitter: quitter ?? WorkspaceAppQuitter(),
        )
        let cleaning = CleaningModel(
            scan: scan,
            marks: marks,
            apps: runningApps,
            moveToTrash: preferences.startWithTrash(in: environment, protecting: dependencies.protectedHome),
        )
        self.scan = scan
        self.marks = marks
        self.runningApps = runningApps
        self.cleaning = cleaning
        let updates = UpdatesModel(updater: updater, preferences: preferences)
        self.updates = updates
        self.dock = DockModel(preferences: preferences, dockIcon: dockIcon ?? ActivationPolicyDockIcon())

        // The view models, on the shared models.
        let finder = finder ?? WorkspaceFileRevealer()
        let window = WindowViewModel()
        self.window = window
        self.overview = OverviewViewModel(
            window: window,
            scan: scan,
            cleaning: cleaning,
            totals: cleaning,
            apps: runningApps,
            preferences: preferences,
            finder: finder,
            pasteboard: pasteboard ?? GeneralPasteboard(),
        )
        self.ringBites = RingBitesViewModel(
            trackpad: trackpad ?? HapticTrackpad(),
            crunch: crunch ?? SystemCrunch(),
            preferences: preferences,
        )
        self.keptFolders = KeptFoldersViewModel(scan: scan, marks: marks)
        self.unrecognizedFolders = UnrecognizedFoldersViewModel(scan: scan, marks: marks, finder: finder)
        self.xcodes = XcodesViewModel(scan: scan, finder: finder)
        self.runtimes = RuntimesViewModel(scan: scan, preferences: preferences)
        self.simulators = SimulatorsViewModel(scan: scan, preferences: preferences, apps: runningApps)
        self.worktrees = WorktreesViewModel(scan: scan, preferences: preferences, finder: finder)
        self.android = AndroidViewModel(window: window, scan: scan, preferences: preferences, finder: finder)
        self.agents = AgentsViewModel(window: window, scan: scan)
        self.biggestThings = BiggestThingsViewModel(
            window: window,
            scan: scan,
            listings: scan,
            apps: runningApps,
            preferences: preferences,
        )
        self.activator = activator ?? ApplicationActivator()
        self.menuBar = MenuBarViewModel(scan: scan, updates: updates, app: self.activator)
        let loginItem = loginItem ?? MainAppLoginItem()
        self.settings = SettingsViewModel(loginItem: loginItem)
        let home = environment["HOME"] ?? NSHomeDirectory()
        self.tool = CommandLineToolViewModel(
            toolLink: toolLink ?? AppLink(.tool, home: home),
            skillLinks: skillLinks ?? AgentSkillLinks(home: home),
        )
        self.rename = AppRenameModel(
            bundle: bundle ?? InstalledAppBundle(),
            loginItem: loginItem,
            arguments: arguments,
        )
        self.spaces = spaces ?? WorkspaceActiveSpace()

        self.wire(apps: workspaceApps)
    }

    /// What a scan's start and end set off in the other models, and what
    /// launching, Xcode or Simulator launching or quitting, a change of
    /// Space and the half-minute tick set off.
    private func wire(apps: WorkspaceRunningApps) {
        self.scan.onStart = { [weak self] in
            guard let self else {
                return
            }

            self.marks.reset()
            self.cleaning.reset()
            Task {
                await self.runningApps.refresh()
            }
        }
        self.scan.onItemsMeasured = { [weak self] stopped in
            if stopped {
                self?.overview.keepSelection()
            } else {
                self?.overview.selectFirstIfNone()
            }
        }
        self.scan.onFinished = { [weak self] in
            self?.checkGrowth()
        }
        self.biggestThings.onOpen = { [weak self] place in
            self?.select(place)
        }
        self.launch.onLaunch = { [weak self] atLogin in
            self?.launched(atLogin: atLogin)
        }
        apps.onChange = { [weak runningApps = self.runningApps] in
            Task {
                await runningApps?.refresh()
            }
        }
        self.spaces.onChange = { [weak menuBar = self.menuBar] in
            menuBar?.activeSpaceChanged()
        }
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard let self else {
                    return
                }

                self.tick(now: Date())
            }
        }
    }

    /// Launching finished. The person opened the app: the window is on its
    /// way, and the app comes to the front. macOS opened it at login:
    /// SwiftUI opens no window then, so the app waits in the menu bar, in
    /// the Dock only as `DockIcon` says with no window open, and leaves the
    /// front to the app in use. The daily scan runs from the half-minute
    /// tick either way.
    ///
    /// First, a copy updated from DevSweep, still called DevSweep.app, takes
    /// its new name and quits, and the renamed copy opens in its place. A
    /// renamed copy turns Open at login back on if macOS lost it, and, in
    /// place of a launch at login, launches as at login.
    func launched(atLogin: Bool) {
        if self.rename.renameAndRelaunch(atLogin: atLogin) {
            self.activator.terminate()
            return
        }

        self.rename.restoreLoginItem()
        let inBackground = atLogin || self.rename.isLaunchAtLogin
        self.dock.launched(withWindow: !inBackground)
        if !inBackground {
            self.activator.activate()
        }
        self.rename.launchingFinished()
    }

    /// Every way to quit asks here: whether the app can go at once. During a
    /// scan it can't: the scan stops, and once its tools have ended, two
    /// seconds at most, the quit goes ahead. Asked again meanwhile, it
    /// still waits, once.
    func quitRequested() -> Bool {
        if self.quitting == nil {
            guard self.scan.isScanTaskRunning else {
                return true
            }

            self.quitting = Task {
                await self.stopScanForQuit()
                self.activator.resumeQuit()
            }
        }
        return false
    }

    /// The scan stops, and the wait for its tools ends with them or after
    /// two seconds, whichever comes first. The other is cancelled, so
    /// quitting never hangs.
    private func stopScanForQuit() async {
        await withTaskGroup { group in
            group.addTask {
                await self.scan.stopForQuit()
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(2))
            }
            await group.next()
            group.cancelAll()
        }
    }

    /// The window is up: a scan, when the preferences ask for one at launch;
    /// in a development build, then a screenshot or a debug run when asked.
    func windowAppeared() async {
        #if DEBUG
        if DebugLaunch.isRequested {
            FileHandle.standardError.write(Data("debug launch: window appeared\n".utf8))
        }
        #endif
        if self.preferences.scanOnLaunch {
            self.scan.scan()
        }
        #if DEBUG
        await Snapshotter.runIfAsked(self)
        await DebugLaunch.run(self)
        #endif
    }

    /// Every half minute: the clock for "3 minutes ago", the free space for
    /// the menu bar, and the daily scan once the last one is a day old, even
    /// when it was in the last launch: at login no window opens to start one.
    /// Not while a clean runs, waits on an answer or checks what to ask: the
    /// scan would take its rows.
    func tick(now: Date) {
        self.scan.tick(now: now)
        if ScanSchedule.isDue(lastScan: self.scan.statusFacts.latestScan, now: now), !self.scan.isScanning,
           !self.scan.isCleaning, self.cleaning.pendingClean == nil, !self.cleaning.isChecking
        {
            self.scan.scan(.daily)
        }
    }
}

extension AppCoordinator {
    /// Posts a notification when DerivedData grew past the threshold since
    /// the last scan, or since a clean after it.
    private func checkGrowth() {
        let derivedData = self.scan.rows[.derivedData]
        guard let alert = GrowthCheck.derivedData(
            previousKilobytes: derivedData?.previous?.kilobytes,
            currentKilobytes: derivedData?.result?.kilobytes,
            thresholdGigabytes: self.preferences.derivedDataGrowthGigabytes,
        )
        else {
            return
        }

        let notifier = self.notifier
        Task {
            await notifier.post(title: alert.title, body: alert.body)
        }
    }
}

#if DEBUG
/// Without scanning, for tests and screenshots.
extension AppCoordinator {
    /// Shows results as if a scan had just measured them.
    func showResults(_ results: [ItemResult]) {
        self.scan.showResults(results)
        self.overview.select(self.scan.tally.ordered.first?.item)
    }

    /// Puts the window back to the moment `measured` items were done.
    func rewindScan(toMeasured measured: Int) {
        self.scan.rewindScan(toMeasured: measured)
        self.marks.reset()
    }
}
#endif

extension View {
    /// Puts the app's models in the environment, for a scene or a test.
    /// Each view then takes only the ones it reads.
    func environment(models app: AppCoordinator) -> some View {
        self.environment(app.preferences)
            .environment(app.scan)
            .environment(app.marks)
            .environment(app.runningApps)
            .environment(app.cleaning)
            .environment(app.updates)
            .environment(app.window)
            .environment(app.overview)
            .environment(app.ringBites)
            .environment(app.keptFolders)
            .environment(app.unrecognizedFolders)
            .environment(app.xcodes)
            .environment(app.runtimes)
            .environment(app.simulators)
            .environment(app.worktrees)
            .environment(app.android)
            .environment(app.agents)
            .environment(app.biggestThings)
            .environment(app.menuBar)
            .environment(app.settings)
            .environment(app.tool)
    }
}
