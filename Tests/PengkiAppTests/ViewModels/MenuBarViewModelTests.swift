import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Menu bar panel")
struct MenuBarViewModelTests {
    @Test
    func `Scan Now starts a scan, isn't there while it runs, and waits when the window couldn't scan either`() {
        let scan = FakeScanning()
        let menuBar = MenuBarViewModel(scan: scan, updates: FakeUpdateChecking(), app: FakeActivator())
        #expect(menuBar.showsScanNow)
        #expect(menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 1)

        scan.isScanning = true
        #expect(!menuBar.showsScanNow, "the line it is on says how far the scan has got")
        #expect(!menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 1, "a scan already runs")

        scan.isScanning = false
        scan.canScanOrStop = false
        #expect(menuBar.showsScanNow)
        #expect(!menuBar.canScanNow)
        menuBar.scanNow()
        #expect(scan.scans == 1)
    }

    @Test
    func `a cache opens in the window`() {
        let window = FakeNavigation(.worktrees)
        let menuBar = MenuBarViewModel(window: window)
        var opened: [Item] = []
        menuBar.onOpenItem = { opened.append($0) }
        menuBar.open(.cache(.homebrew))
        #expect(window.screen == .cache(.homebrew))
        #expect(opened.isEmpty)

        menuBar.open(.apart(.simulators))
        #expect(window.screen == .cache(.xcode))
        #expect(opened == [.simulators])
    }

    @Test
    func `a tick changes what the ticked caches add up to, and is there the next launch`() {
        let results = FakeScanResults([
            ItemResult(.derivedData, kilobytes: 8000),
            ItemResult(.npmCache, kilobytes: 1000),
        ])
        let storage = InMemoryPreferencesStore()
        let menuBar = MenuBarViewModel(results: results, preferences: Preferences(storage: storage))
        #expect(menuBar.caches.kilobytes == 9000)
        menuBar.toggle(.xcode)
        #expect(menuBar.caches.kilobytes == 1000)
        let relaunched = MenuBarViewModel(results: results, preferences: Preferences(storage: storage))
        #expect(relaunched.caches.ticked == [.npm])
    }

    @Test
    func `Check for Updates… asks the updates, and waits while a check runs`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        #expect(menuBar.showsCheckForUpdates)
        #expect(menuBar.canCheckForUpdates)
        menuBar.checkForUpdates()
        #expect(updates.checks == 1)
        updates.canCheck = false
        #expect(!menuBar.canCheckForUpdates)
    }

    @Test
    func `a found update shows a dot and a row that brings up Sparkle's window`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        #expect(!menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == nil)
        #expect(menuBar.glyphLabel == BuildIdentity.current.appName)

        updates.waitingUpdate = .available
        #expect(menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == .available)
        #expect(menuBar.glyphLabel == "\(BuildIdentity.current.appName), update available")
        menuBar.chooseWaitingUpdate()
        #expect(updates.checks == 1, "Sparkle brings the waiting update to the front")
        #expect(updates.installs == 0)
    }

    @Test
    func `a downloaded update keeps the dot, and its row installs it`() {
        let updates = FakeUpdateChecking()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: FakeActivator())
        updates.waitingUpdate = .ready
        #expect(menuBar.showsUpdateDot)
        #expect(menuBar.waitingUpdate == .ready)
        menuBar.chooseWaitingUpdate()
        #expect(updates.installs == 1)
        #expect(updates.checks == 0)
    }

    @Test(arguments: [nil, WaitingUpdate.available, .ready])
    func `an update's row closes the panel and brings the app to the front before Sparkle starts`(
        waiting: WaitingUpdate?,
    ) {
        let updates = FakeUpdateChecking()
        let app = FakeActivator()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: updates, app: app)
        updates.waitingUpdate = waiting
        var before: [(closes: Int, activations: Int)] = []
        updates.onStart = {
            before.append((menuBar.closeRequests, app.activations))
        }

        if waiting == nil {
            menuBar.checkForUpdates()
        } else {
            menuBar.chooseWaitingUpdate()
        }
        #expect(before.count == 1)
        #expect(before.first?.closes == 1, "the panel would stay open over Sparkle's window")
        #expect(before.first?.activations == 1, "Sparkle's window would open behind the app in front")
        #expect(app.activations == 1)
    }

    @Test
    func `an update's row that is gone when it is chosen does nothing`() {
        let app = FakeActivator()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: FakeUpdateChecking(), app: app)
        menuBar.chooseWaitingUpdate()
        #expect(menuBar.closeRequests == 0)
        #expect(app.activations == 0)
    }

    @Test
    func `a change of Space asks the panel to close, each time, as a menu would`() {
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: FakeUpdateChecking(), app: FakeActivator())
        #expect(menuBar.closeRequests == 0)
        menuBar.activeSpaceChanged()
        #expect(menuBar.closeRequests == 1)
        menuBar.activeSpaceChanged()
        #expect(menuBar.closeRequests == 2, "a panel opened again closes on the next change too")
    }

    @Test
    func `opening the window, Settings or About closes the panel and brings the app to the front, and Quit quits it`() {
        let app = FakeActivator()
        let menuBar = MenuBarViewModel(scan: FakeScanning(), updates: FakeUpdateChecking(), app: app)
        menuBar.bringToFront()
        #expect(menuBar.closeRequests == 1, "the panel would stay open over the window")
        #expect(app.activations == 1)
        #expect(!app.terminated)
        menuBar.quit()
        #expect(app.terminated)
    }
}
