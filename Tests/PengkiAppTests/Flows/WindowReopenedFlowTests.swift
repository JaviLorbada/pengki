import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// What opening the window does to the last scan, with the real models on a
/// fake home whose Trash is a folder too.
@MainActor
@Suite("Opening the window again, end to end")
struct WindowReopenedFlowTests {
    private let fake = FakeApp()

    /// Opens the window, and whether that started a scan, which on a small
    /// home can be over by then.
    private func opensWithScan(_ app: AppCoordinator, after seconds: TimeInterval = 0) async -> Bool {
        let before = app.scan.lastScan
        await app.windowAppeared(now: Date().addingTimeInterval(seconds))
        return app.scan.isScanning || app.scan.lastScan != before
    }

    /// An app whose scans wait on simctl until they are stopped.
    private func appWithSlowSimctl() -> (AppCoordinator, WaitingRunner) {
        let runner = WaitingRunner()
        var tools = Tools.unavailable
        tools.simctl = LiveSimctlClient(runner: runner)
        return (self.fake.scanningApp(dependencies: Dependencies(tools: tools)), runner)
    }

    @Test
    func `soon after a scan it keeps the rows, the marks and Put Back, and an hour after it scans`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.canPutBack == true && !app.scan.isCleaning }.met()
        app.marks.setMarked(.swiftpmCache, true)
        let rows = app.scan.rows.mapValues(\.result)

        #expect(await !self.opensWithScan(app))
        #expect(app.marks.marked == [.swiftpmCache] && app.scan.rows.mapValues(\.result) == rows)
        #expect(app.scan.rows[.npmCache]?.canPutBack == true)

        #expect(await self.opensWithScan(app, after: 3600))
        app.scan.stopScan()
    }

    @Test
    func `it scans when nothing was in this launch, however recent the last launch's scan`() async throws {
        let app = try self.fake.relaunchedApp(lastScan: Date())
        #expect(await self.opensWithScan(app))
        app.scan.stopScan()
    }

    @Test
    func `it scans after a scan was stopped`() async {
        let (app, runner) = self.appWithSlowSimctl()
        app.scan.scan()
        await Condition { !runner.started.isEmpty }.met()
        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()
        #expect(app.scan.lastScan != nil)

        #expect(await self.opensWithScan(app))
        app.scan.stopScan()
    }

    @Test
    func `a scan still listing goes on, and one stopped there starts again`() async {
        let (app, runner) = self.appWithSlowSimctl()
        // Nothing holds the items: only the listing waits.
        app.preferences.skippedItems = [.simulators]
        app.scan.scan()
        await Condition { !app.scan.isScanning && !runner.started.isEmpty }.met()
        #expect(await !self.opensWithScan(app))
        #expect(app.scan.isLoadingExtras)
        #expect(runner.stopped.isEmpty)

        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()
        #expect(await self.opensWithScan(app))
        app.scan.stopScan()
    }

    @Test
    func `it scans once Settings changed what to look for or where, as Settings says`() async {
        let app = await self.fake.scannedApp()
        app.preferences.skippedItems = [.npmCache]
        #expect(await self.opensWithScan(app))
        await Condition { !app.scan.isScanTaskRunning }.met()
        #expect(await !self.opensWithScan(app))
    }

    @Test
    func `with the setting off it never scans`() async {
        let app = await self.fake.scannedApp()
        app.preferences.scanOnLaunch = false
        #expect(await !self.opensWithScan(app, after: 25 * 3600))
    }
}
