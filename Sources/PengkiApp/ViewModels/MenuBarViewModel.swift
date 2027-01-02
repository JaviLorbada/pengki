import Observation
import PengkiKit

/// The menu bar item's own state and actions, and its panel's: the caches'
/// ticks, cleaning those ticked and putting them back, opening a cache in the
/// window, an update that waits, Scan Now, Check for Updates…, bringing the app
/// to the front once the window, Settings or About opens, and before Sparkle's
/// windows do, Quit, and closing the panel when the active Space changes, an
/// update takes over or it opened a window. What the last scan found the panel
/// reads from the scan as it is, through `Tally` and `StatusText`.
@MainActor
@Observable
final class MenuBarViewModel {
    /// How many times the panel was asked to close. The panel closes on
    /// each new request, with SwiftUI's own action.
    private(set) var closeRequests = 0
    /// What the panel's last clean was asked to take, until a tick changes
    /// or a scan starts.
    private var lastCleaned: [Item] = []
    /// What the panel's clean that runs was asked to take; nothing while the
    /// window's does.
    private var trashing: [Item] = []
    private let scan: any Scanning
    private let results: any ScanResults
    private let cleaning: any PanelCleaning
    private let apps: any RunningApps
    private let window: any Navigation
    private let preferences: Preferences
    private let updates: any UpdateChecking
    private let app: any AppActivating

    init(
        scan: any Scanning,
        results: any ScanResults,
        cleaning: any PanelCleaning,
        apps: any RunningApps,
        window: any Navigation,
        preferences: Preferences,
        updates: any UpdateChecking,
        app: any AppActivating,
    ) {
        self.scan = scan
        self.results = results
        self.cleaning = cleaning
        self.apps = apps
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
        PanelCaches(self.results.tally, chosen: self.preferences.panelCaches, cleaning: self.trashing)
    }

    /// The pieces of the ring a clean eats, this panel's or the window's.
    /// Only the bites read it: it changes ten times a second while an item
    /// is deleted.
    var meal: RingMeal {
        RingMeal(
            bites: self.caches.bites(removedBytes: self.results.removedBytes),
            isCleaning: self.results.isCleaning,
            cleanNumber: self.cleanNumber,
        )
    }

    /// The clean that runs, or ran last, by number.
    var cleanNumber: Int {
        self.results.cleansBegun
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
        self.lastCleaned = []
    }

    /// The rows are new, so what is cleaned from now on isn't the panel's.
    func scanStarted() {
        self.lastCleaned = []
    }

    /// Opens a cache that was cleaned in the window, whose scene then closes
    /// the panel with `bringToFront()`.
    func open(_ family: Family) {
        self.window.open(.cache(family))
    }

    /// When the last scan was, or how much the last clean moved.
    var statusLine: String {
        self.trashed.map { "\(SizeText.of(kilobytes: $0)) is in the Trash." }
            ?? StatusText.menuBar(self.results.statusFacts)
    }

    /// Where what is ticked goes, or why Clean asks first; after a clean, why
    /// there is no more free space yet, and with nothing left here, what the
    /// window still can clean.
    var note: String {
        self.offersPutBack
            ? "Empty it to get the space back."
            : self.question?.line ?? self.leftInWindow ?? "What you clean goes to the Trash."
    }

    private var leftInWindow: String? {
        let names = self.caches.leftInWindow.map { $0.questionName(leads: false) }
        return self.caches.hasNothingToClean && !names.isEmpty
            ? "Open \(ProductInfo.name) to clean \(names.joined(separator: " and "))."
            : nil
    }

    /// Why Clean has to ask first, which the window does; nil when it doesn't.
    private var question: PanelQuestion? {
        self.caches.question(running: self.apps.running)
    }

    /// "Clean 22.3 GB", or "Clean 22.3 GB…" when it asks first. With no size
    /// while a scan is still counting it, or with none to say.
    var cleanTitle: String {
        if self.isCleaning {
            return "Cleaning…"
        }
        if self.scan.isScanning {
            return "Clean"
        }
        let kilobytes = self.caches.kilobytes
        let title = kilobytes == 0 ? "Clean" : "Clean \(SizeText.of(kilobytes: kilobytes))"
        return self.question == nil ? title : "\(title)…"
    }

    /// Not while something is put back, which takes the rows too.
    private var isCleaning: Bool {
        self.results.tally.rows.contains { $0.state == .cleaning }
    }

    var canClean: Bool {
        self.results.canBeginCleaning && !self.caches.items.isEmpty
    }

    /// Moves what is ticked to the Trash, without a window. When it has to
    /// ask first, or left something alone, the window opens to say so, and a
    /// question or a notice already there comes first. The ticks stay as they
    /// are: after this, others would be the biggest.
    func clean() async {
        guard self.canClean else {
            return
        }

        let caches = self.caches
        self.preferences.panelCaches = caches.ticked
        guard self.cleaning.canAsk else {
            self.lastCleaned = []
            self.window.open(.overview)
            return
        }

        self.lastCleaned = caches.items
        if self.question == nil {
            self.trashing = caches.items
            await self.cleaning.trash(caches.items)
            self.trashing = []
            self.openWindowIfItHasToSay()
        } else {
            self.window.open(.overview)
            await self.cleaning.requestTrash(caches.items)
        }
    }

    /// How much of the last clean can be put back; nil once a scan has
    /// replaced the rows, or all of it is back.
    private var trashed: Int64? {
        self.isCleaning ? nil : self.cleaning.kilobytesInTrash(of: self.lastCleaned)
    }

    /// Whether Put Back takes Clean's place.
    var offersPutBack: Bool {
        self.trashed != nil
    }

    var canPutBack: Bool {
        self.offersPutBack && self.results.canBeginCleaning
    }

    /// Puts back what the last clean moved. The window opens to say what
    /// couldn't come.
    func putBack() async {
        guard self.canPutBack else {
            return
        }

        await self.cleaning.putBack(self.lastCleaned)
        self.openWindowIfItHasToSay()
    }

    private func openWindowIfItHasToSay() {
        if !self.cleaning.canAsk {
            self.window.open(.overview)
        }
    }

    /// Only beside when the last scan was.
    var showsScanNow: Bool {
        !self.scan.isScanning && !self.offersPutBack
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
