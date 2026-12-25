import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Scanning again")
struct ScanModelScanAgainTests {
    @Test
    func `scanning again while the listings load stops the last scan, which leaves the new one running`() async {
        let fake = FakeApp()
        let runner = WaitingRunner()
        var tools = Tools.unavailable
        tools.simctl = LiveSimctlClient(runner: runner)
        tools.brew = LiveBrewClient(runner: runner)
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        // Nothing holds the first scan's items: only its listing waits.
        preferences.skippedItems = [.homebrew, .simulators]
        let scan = fake.scanModel(preferences: preferences, dependencies: Dependencies(tools: tools))
        scan.showListings(extras: sampleExtras, android: nil)
        var stops = 0
        scan.onItemsMeasured = { stopped in stops += stopped ? 1 : 0 }
        scan.scan()
        await Condition { !scan.isScanning && !runner.started.isEmpty }.met()
        #expect(scan.isLoadingExtras)
        #expect(scan.canScanOrStop)
        let firstListing = runner.started

        // Homebrew holds the second one.
        preferences.skippedItems = [.simulators]
        scan.scan()
        await Condition { scan.rows[.homebrew]?.state == .measuring && runner.stopped.starts(with: firstListing) }
            .met(within: .seconds(10))
        #expect(scan.isScanning)
        #expect(scan.isScanTaskRunning)
        #expect(scan.isLoadingExtras)
        #expect(scan.extras?.runtimes == sampleExtras.runtimes, "the last listing stays until the new one is in")
        #expect(scan.beginCleaning() == nil)
        #expect(await !scan.removeRuntime(sampleExtras.runtimes[0]))
        #expect(stops == 0)

        scan.stopScan()
        await Condition { !scan.isScanTaskRunning && runner.stopped.contains("brew cleanup --prune=all --dry-run") }
            .met(within: .seconds(10))
        #expect(scan.rows[.homebrew]?.state == .notMeasured)
        #expect(stops == 1)
    }
}
