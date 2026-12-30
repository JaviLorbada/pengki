import Observation
import PengkiKit

/// The menu bar item's own state and actions, and its panel's: the caches'
/// ticks, cleaning those ticked, opening a cache in the window, an update that
/// waits, Scan Now, Check for Updates…, bringing the app to the front once the
/// window, Settings or About opens, and before Sparkle's windows do, Quit, and
/// closing the panel when the active Space changes, an update takes over or it
/// opened a window. What the last scan found the panel reads from the scan as
/// it is, through `Tally` and `StatusText`.
@MainActor
@Observable
final class MenuBarViewModel {
    /// How many times the panel was asked to close. The panel closes on
    /// each new request, with SwiftUI's own action.
    private(set) var closeRequests = 0
    /// Selects an item that has a row of its own in the panel, once the
    /// window shows its cache.
    var onOpenItem: ((Item) -> Void)?
    private let scan: any Scanning
    private let results: any ScanResults
    private let cleaning: any PanelCleaning
    private let window: any Navigation
    private let preferences: Preferences
    private let updates: any UpdateChecking
    private let app: any AppActivating

    init(
        scan: any Scanning,
        results: any ScanResults,
        cleaning: any PanelCleaning,
        window: any Navigation,
        preferences: Preferences,
        updates: any UpdateChecking,
        app: any AppActivating,
    ) {
        self.scan = scan
        self.results = results
        self.cleaning = cleaning
        self.window = window
        self.preferences = preferences
        self.updates = updates
        self.app = app
    }

    /// The active Space changed. The panel closes, as a menu does, so it
    /// isn't left open on a Space no longer in front, and the next click
    /// on the item opens it on the one that is.
    func activeSpaceChanged() {
        self.closeRequests += 1
    }

    /// The caches with their ticks, as chosen here before.
    var caches: PanelCaches {
        PanelCaches(self.results.tally, chosen: self.preferences.panelCaches)
    }

    /// Not while a clean takes what is ticked.
    var canTick: Bool {
        !self.results.isCleaning
    }

    func toggle(_ family: Family) {
        guard self.canTick else {
            return
        }

        self.preferences.panelCaches = self.caches.toggling(family)
    }

    /// Opens a cache the panel can't clean in the window, whose scene then
    /// closes the panel with `bringToFront()`.
    func open(_ entry: PanelEntry) {
        self.window.open(.cache(entry.family))
        if case let .apart(item) = entry {
            self.onOpenItem?(item)
        }
    }

    /// "Clean 22.3 GB", with no size while a scan is still counting it, or
    /// with none to say.
    var cleanTitle: String {
        // Not while something is put back, which takes the rows too.
        if self.results.tally.rows.contains(where: { $0.state == .cleaning }) {
            return "Cleaning…"
        }
        let kilobytes = self.caches.kilobytes
        return self.scan.isScanning || kilobytes == 0 ? "Clean" : "Clean \(SizeText.of(kilobytes: kilobytes))"
    }

    var canClean: Bool {
        self.results.canBeginCleaning && !self.caches.items.isEmpty
    }

    /// Opens the window and cleans what is ticked there, where it asks what
    /// it has to, says what went and can be put back. A question or a notice
    /// the window already shows comes first. The ticks stay as they are: after
    /// this, others would be the biggest.
    func clean() async {
        guard self.canClean else {
            return
        }

        let caches = self.caches
        self.preferences.panelCaches = caches.ticked
        self.window.open(.overview)
        if self.cleaning.canAsk {
            await self.cleaning.requestClean(caches.items)
        }
    }

    /// Not beside "Scanning, 3 of 11 items measured."
    var showsScanNow: Bool {
        !self.scan.isScanning
    }

    /// Scan Now uses the same lock as Scan Again in the window.
    var canScanNow: Bool {
        !self.scan.isScanning && self.scan.canScanOrStop
    }

    func scanNow() {
        guard self.canScanNow else {
            return
        }

        self.scan.scan()
    }

    /// Only in a build that updates itself, as in the app menu.
    var showsCheckForUpdates: Bool {
        self.updates.isAvailable
    }

    /// Not while a check is already looking or downloading.
    var canCheckForUpdates: Bool {
        self.updates.canCheck
    }

    func checkForUpdates() {
        self.makeWayForUpdates()
        self.updates.checkForUpdates()
    }

    /// An update the automatic check found that waits: its row heads the
    /// panel's items, while the menu bar item shows a dot.
    var waitingUpdate: WaitingUpdate? {
        self.updates.waitingUpdate
    }

    var showsUpdateDot: Bool {
        self.waitingUpdate != nil
    }

    /// What VoiceOver reads for the glyph, before the free space: the app,
    /// and the update its dot shows.
    var glyphLabel: String {
        let name = BuildIdentity.current.appName
        return self.showsUpdateDot ? "\(name), update available" : name
    }

    /// The waiting update's row: Sparkle brings a found update to the front,
    /// and a downloaded one installs and relaunches the app.
    func chooseWaitingUpdate() {
        switch self.waitingUpdate {
        case .available:
            self.checkForUpdates()
        case .ready:
            self.makeWayForUpdates()
            self.updates.installUpdate()
        case nil:
            break
        }
    }

    /// Closes the panel, as choosing a menu item would, and brings the app to
    /// the front for Sparkle's windows and alerts, which would otherwise open
    /// behind the app in front. It has to happen before Sparkle starts, while
    /// the click is being handled: macOS decides whether an app may come to
    /// the front from what the person just did, and Sparkle asks only later,
    /// once it has looked for an installer already at work.
    private func makeWayForUpdates() {
        self.closeRequests += 1
        self.app.activate()
    }

    /// Once the panel has opened the window, Settings or About, which only a
    /// view can, with SwiftUI's actions: the panel closes, as a menu does, or
    /// it would stay over them. With the app out of the Dock, they would
    /// otherwise open behind the app in front.
    func bringToFront() {
        self.closeRequests += 1
        self.app.activate()
    }

    func quit() {
        self.app.terminate()
    }
}
