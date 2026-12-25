import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Removing from the last scan's lists")
struct ScanModelRemovalTests {
    @Test
    func `what was removed from the last scan's lists stays removed on the next launch`() async throws {
        let fake = FakeApp()
        let store = InMemoryScanStore()
        var tools = Tools.unavailable
        tools.simctl = LiveSimctlClient(runner: RuntimeRemovalRunner())
        let dependencies = Dependencies(tools: tools)
        let home = try #require(fake.scanModel().policy?.homeReal)
        let saved = SavedScan(date: .distantPast, home: home, results: sampleResults, extras: sampleExtras)
        try store.save(saved)

        // Removed from the list the last launch left, before any new scan.
        let scan = fake.scanModel(store: store, dependencies: dependencies)
        #expect(scan.extras?.runtimes == sampleExtras.runtimes)
        #expect(await scan.removeRuntime(sampleExtras.runtimes[0]))

        let next = fake.scanModel(store: store, dependencies: dependencies)
        #expect(next.extras?.runtimes == [])
        let kept = try #require(store.load(home: home))
        #expect(kept.results == saved.results && kept.date == saved.date, "the rest of the scan is as it was")
    }
}
