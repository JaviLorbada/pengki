import Foundation
import Observation
import PengkiKit
import Synchronization
import Testing
@testable import PengkiApp

extension ScanModel {
    /// The overview's status line, from the scan's facts alone.
    fileprivate var statusLine: String {
        StatusText.overview(self.statusFacts, runningApps: [], trashedKilobytes: 0, deletedKilobytes: 0)
    }
}

@MainActor
@Suite("Scanning")
struct ScanModelTests {
    @Test
    func `rows go largest first, then the one being measured, then the rest by the last scan's size`() {
        let fake = FakeApp()
        let scan = fake.scanModel()
        scan.showResults(sampleResults.filter { scan.scanOrder.contains($0.item) })
        scan.rewindScan(toMeasured: 3)
        let order = scan.scanOrder
        let size = { (item: Item) in sampleResults.first { $0.item == item }?.kilobytes ?? 0 }

        let measured = order.prefix(3).sorted { size($0) > size($1) }
        let waiting = order.dropFirst(4).sorted { size($0) > size($1) }
        #expect(scan.tally.ordered.map(\.item) == measured + [order[3]] + waiting)
        #expect(scan.tally.measuringItems == [order[3]])
        #expect(scan.tally.measuredCount == 3)
        #expect(scan.tally.showsPrevious)
    }

    @Test
    func `the ring weighs each row by what is known of its size`() throws {
        let fake = FakeApp()
        let scan = fake.scanModel()
        scan.showResults(sampleResults.filter { scan.scanOrder.contains($0.item) })
        scan.rewindScan(toMeasured: 3)
        let order = scan.scanOrder
        let row = { (index: Int) in try #require(scan.rows[order[index]]) }

        // Measured: its size. Being measured: the count so far. Waiting: the last scan's size.
        #expect(try scan.tally.chartWeight(row(0)) == Double(row(0).kilobytes))
        #expect(try scan.tally.chartWeight(row(3)) == Double(row(3).progressBytes / 1024))
        #expect(try scan.tally.chartWeight(row(5)) == Double(row(5).previous?.kilobytes ?? -1))
    }

    @Test
    func `a stopped scan says how far it got`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let scan = fake.scanModel()
        scan.scan()
        scan.stopScan()
        await Condition { !scan.isScanTaskRunning }.met()
        #expect(!scan.isScanning)
        let notMeasured = scan.scanOrder.filter { scan.rows[$0]?.state == .notMeasured }
        #expect(scan.statusFacts.notMeasured == notMeasured.count)
        if notMeasured.isEmpty {
            #expect(scan.statusLine.hasPrefix("Scanned just now"))
        } else {
            #expect(scan.statusLine
                .hasPrefix("Stopped after \(scan.tally.measuredCount) of \(scan.scanOrder.count) items."))
        }
    }

    @Test
    func `quitting stops a scan and every tool it started`() async {
        let fake = FakeApp()
        let runner = WaitingRunner()
        var tools = Tools.unavailable
        tools.simctl = LiveSimctlClient(runner: runner)
        tools.brew = LiveBrewClient(runner: runner)
        tools.xcodeDefaults = LiveXcodeDefaults(runner: runner)
        tools.xcodeSelect = LiveXcodeSelect(runner: runner)
        tools.git = LiveGitClient(runner: runner)
        let scan = ScanModel(
            environment: fake.environment(),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            dependencies: Dependencies(tools: tools),
        )
        scan.scan()
        await Condition { runner.started.contains("brew cleanup --prune=all --dry-run") && runner.started.count > 1 }
            .met()

        await scan.stopForQuit()
        await Condition { !scan.isScanTaskRunning && runner.stopped.count == runner.started.count }.met()
        #expect(runner.stopped.sorted() == runner.started.sorted())
        #expect(scan.rows[.homebrew]?.state == .notMeasured)
    }

    @Test
    func `a scan tells the coordinator it started, its items are measured, and it is all in`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let scan = fake.scanModel()
        var heard: [String] = []
        scan.onStart = { heard.append("start") }
        scan.onItemsMeasured = { stopped in heard.append(stopped ? "stopped" : "measured") }
        scan.onFinished = { heard.append("finished") }
        await scan.scanAndWait()
        #expect(heard == ["start", "measured", "finished"])
    }

    @Test
    func `a project folder macOS doesn't allow the scan to read gets a note saying where to allow it`() async {
        let fake = FakeApp()
        fake.write(16, to: "Work/App")
        let scan = fake.scanModel(
            projectFolders: "\(fake.home.path)/Work",
            dependencies: Dependencies(tools: .unavailable, walker: RefusingWalk()),
        )
        await scan.scanAndWait()
        #expect(scan.warnings.count == 1)
        let note = scan.warnings.first ?? ""
        #expect(note.hasPrefix("Skipped /"))
        #expect(note.hasSuffix(
            "/Work: macOS didn't allow access to it. Allow it in System Settings > Privacy & Security > "
                + "Files & Folders.",
        ))
    }

    @Test
    func `a scan lists the worktrees on their own and is timed once they're in`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let scan = fake.scanModel()
        scan.scan()
        #expect(scan.isLoadingWorktrees)

        await Condition { !scan.isScanTaskRunning }.met()
        #expect(!scan.isLoadingWorktrees)
        #expect(scan.extras?.worktrees == [])
        #expect(scan.scanTiming != nil)
    }

    @Test
    func `a clean takes the rows, and a scan waits until it gives them back`() {
        let fake = FakeApp()
        let scan = fake.scanModel()
        #expect(scan.beginCleaning() != nil)
        #expect(scan.beginCleaning() == nil, "one clean at a time")
        #expect(!scan.canScanOrStop)
        scan.scan()
        #expect(!scan.isScanning)

        scan.endCleaning(warnings: ["Skipped Xcode builds: Xcode is open."])
        #expect(scan.canScanOrStop)
        #expect(scan.warnings == ["Skipped Xcode builds: Xcode is open."])
        scan.scan()
        #expect(scan.isScanning)
        #expect(scan.beginCleaning() == nil, "no clean while scanning")
        scan.stopScan()
    }

    @Test
    func `a view redrawn while a clean's end lands still hears that it ended`() {
        let scan = FakeApp().scanModel()
        #expect(scan.beginCleaning() != nil)
        let heard = Mutex(false)
        // As SwiftUI can, after an animated change: draw the view again from
        // inside the change, before it lands, and observe it from there.
        let redraw: @MainActor @Sendable () -> Void = {
            withObservationTracking {
                _ = scan.isCleaning
            } onChange: {
                heard.withLock { $0 = true }
            }
        }
        withObservationTracking {
            _ = scan.isCleaning
        } onChange: {
            MainActor.assumeIsolated {
                redraw()
            }
        }
        scan.endCleaning(warnings: [])
        #expect(heard.withLock { $0 })
    }

    @Test
    func `the preferences apply from the next scan: skipped items leave the rows`() {
        let fake = FakeApp()
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        let scan = fake.scanModel(preferences: preferences)
        #expect(scan.scanOrder.contains(.homebrew))
        preferences.skippedItems = [.homebrew]
        #expect(scan.scanOrder.contains(.homebrew), "not before the next scan")
        scan.scan()
        #expect(!scan.scanOrder.contains(.homebrew))
        #expect(scan.engine?.config.skipped == [.homebrew])
        scan.stopScan()
    }

    @Test(arguments: [true, false])
    func `a removal holds off other operations and refreshes only on success`(succeeds: Bool) async {
        let fake = FakeApp()
        let tool = RuntimeRemovalRunner()
        let scan = self.removalScan(fake, tool: tool)
        scan.showListings(extras: sampleExtras, android: nil)
        let completion = AsyncStream<Bool>.makeStream()
        tool.remove = {
            var results = completion.stream.makeAsyncIterator()
            return await results.next() ?? false
        }
        let runtime = sampleExtras.runtimes[0]
        let removal = Task {
            await scan.removeRuntime(runtime)
        }
        await Condition { tool.removalCount == 1 }.met()

        #expect(scan.isRemovingListing)
        #expect(!scan.canScanOrStop)
        scan.scan()
        #expect(!scan.isScanTaskRunning)
        #expect(scan.beginCleaning() == nil)
        tool.remove = { true }
        #expect(await !scan.removeRuntime(runtime))
        #expect(tool.removalCount == 1)
        completion.continuation.yield(succeeds)
        completion.continuation.finish()
        #expect(await removal.value == succeeds)
        #expect(tool.listingCount == (succeeds ? 1 : 0))
        #expect(scan.extras?.runtimes == (succeeds ? [] : sampleExtras.runtimes))
        #expect(!scan.isRemovingListing)
        #expect(scan.canScanOrStop)
    }

    @Test
    func `listing again after a removal says the worktrees are being listed too`() async {
        let fake = FakeApp()
        let tool = RuntimeRemovalRunner()
        let scan = self.removalScan(fake, tool: tool)
        scan.showListings(extras: sampleExtras, android: nil)
        let listed = AsyncStream<Void>.makeStream()
        tool.list = {
            for await _ in listed.stream {}
        }
        let removal = Task {
            await scan.removeRuntime(sampleExtras.runtimes[0])
        }
        await Condition { tool.listingCount == 1 }.met()
        #expect(scan.isLoadingExtras)
        #expect(scan.isLoadingWorktrees)

        listed.continuation.finish()
        #expect(await removal.value)
        #expect(!scan.isLoadingWorktrees)
    }

    @Test
    func `a scan or clean keeps removal from reaching the tool`() async {
        let fake = FakeApp()
        let tool = RuntimeRemovalRunner()
        let scan = self.removalScan(fake, tool: tool)
        let runtime = sampleExtras.runtimes[0]
        #expect(scan.beginCleaning() != nil)
        #expect(await !scan.removeRuntime(runtime))
        scan.endCleaning(warnings: [])
        scan.scan()
        #expect(scan.isScanning)
        #expect(await !scan.removeRuntime(runtime))
        #expect(tool.removalCount == 0)
        scan.stopScan()
        await Condition { !scan.isScanTaskRunning }.met()
    }

    private func removalScan(_ fake: FakeApp, tool: RuntimeRemovalRunner) -> ScanModel {
        var tools = Tools.unavailable
        tools.simctl = LiveSimctlClient(runner: tool)
        return ScanModel(
            environment: fake.environment(),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            dependencies: Dependencies(tools: tools),
        )
    }
}

@MainActor
@Suite("Remembering the last scan")
struct ScanMemoryTests {
    @Test
    func `A finished scan is shown, dimmed, on the next launch until a new one replaces it`() async {
        let fake = FakeApp()
        fake.write(64, to: "Library/Caches/org.swift.swiftpm")
        fake.write(32, to: ".npm/_cacache")

        let first = fake.scanModel(store: nil)
        await first.scanAndWait()
        let total = first.tally.reclaimableKilobytes
        #expect(total >= 96)
        #expect(FileManager.default
            .fileExists(atPath: "\(fake.home.path)/Library/Application Support/Pengki/last-scan.json"))

        let next = fake.scanModel(store: nil)
        #expect(next.statusLine.hasPrefix("Last scanned"))
        #expect(next.tally.showsPrevious)
        #expect(next.tally.reclaimableKilobytes == total)
        #expect(next.rows[.swiftpmCache]?.showsPrevious == true)
        #expect(next.rows[.swiftpmCache]?.shownKilobytes == first.rows[.swiftpmCache]?.kilobytes)
        #expect(next.tally.live.isEmpty, "nothing from the last scan can be cleaned")

        await next.scanAndWait()
        #expect(!next.tally.showsPrevious)
        #expect(next.rows[.swiftpmCache]?.state == .measured)
        #expect(next.statusLine.hasPrefix("Scanned just now"))
    }

    @Test
    func `A scan of another home is not shown`() async throws {
        let fake = FakeApp()
        let other = FakeApp()
        other.write(16, to: ".npm/_cacache")
        await other.scanModel(store: nil).scanAndWait()
        let saved = "\(other.home.path)/Library/Application Support/Pengki/last-scan.json"
        let copy = "\(fake.home.path)/Library/Application Support/Pengki/last-scan.json"
        try FileManager.default.createDirectory(
            atPath: URL(fileURLWithPath: copy).deletingLastPathComponent().path(percentEncoded: false),
            withIntermediateDirectories: true,
        )
        try FileManager.default.copyItem(atPath: saved, toPath: copy)

        let scan = fake.scanModel(store: nil)
        #expect(!scan.tally.showsPrevious)
        #expect(scan.statusLine == "Not scanned yet.")
    }

    @Test
    func `A scan lists the coding agents, and the next launch shows the ones it found`() async throws {
        let fake = FakeApp()
        let store = InMemoryScanStore()
        let first = fake.scanModel(store: store)
        await first.scanAndWait()
        #expect(first.agents == [], "the fake home has none")
        #expect(!first.isLoadingAgents)

        var saved = try #require(first.policy.flatMap { store.load(home: $0.homeReal) })
        #expect(saved.agents == [])
        saved.agents = [AgentTool(name: "Atlas", parts: [AgentPart(kind: .caches, paths: [], kilobytes: 8)])]
        try store.save(saved)
        #expect(fake.scanModel(store: store).agents == saved.agents)
    }

    @Test
    func `while measuring, an item counts toward the totals`() {
        var row = ScanRow(item: .derivedData)
        row.state = .measuring
        row.progressBytes = 5 * 1024 * 1024
        #expect(row.isCounting)
        #expect(row.shownKilobytes == 5 * 1024)
        row.previous = ItemResult(item: .derivedData, paths: ["/dd"], kilobytes: 900, location: "")
        #expect(row.shownKilobytes == 5 * 1024, "the running count, not the last scan, once it is measuring")
        row.state = .waiting
        #expect(row.showsPrevious)
        #expect(row.shownKilobytes == 900)
    }
}

extension ScanModelTests {
    @Test
    func `a clean's count leaves the rows alone, so only what shows it redraws`() throws {
        let scan = FakeApp().scanModel()
        scan.showResults(sampleResults.filter { scan.scanOrder.contains($0.item) })
        let item = try #require(scan.tally.live.first?.item)
        #expect(scan.beginCleaning() != nil)
        scan.startCleaning(item)
        let redrawn = Mutex(false)
        withObservationTracking {
            _ = scan.rows
        } onChange: {
            redrawn.withLock { $0 = true }
        }

        scan.cleaningProgress(item, removedBytes: 4096)
        #expect(!redrawn.withLock { $0 }, "ten times a second, every view reading the rows would redraw")
        #expect(scan.removedBytes(of: item) == 4096)

        scan.finishCleaning(item, outcome: nil)
        #expect(scan.removedBytes(of: item) == 0)
    }

    @Test
    func `the free space is measured again once a clean ends, and every half minute`() async {
        let freeSpace = FakeFreeSpace(bytes: 42 * 1024 * 1024)
        var tools = Tools.unavailable
        tools.freeSpace = freeSpace
        let fake = FakeApp()
        let scan = fake.scanModel(dependencies: Dependencies(tools: tools))
        #expect(scan.beginCleaning() != nil)
        scan.endCleaning(warnings: [])
        await Condition { scan.diskSpace?.freeKilobytes == 42 * 1024 }.met()

        freeSpace.set(43 * 1024 * 1024)
        scan.tick(now: Date())
        await Condition { scan.diskSpace?.freeKilobytes == 43 * 1024 }.met()
    }
}

@MainActor
@Suite("Rows a clean takes whole")
struct ScanTakenWholeTests {
    @Test
    func `a clean of parts takes only their share of the row, and the next clean starts afresh`() throws {
        let fake = FakeApp()
        let scan = fake.scanModel()
        scan.showResults(sampleResults.filter { scan.scanOrder.contains($0.item) })
        let whole = scan.scanOrder[0]
        let parts = scan.scanOrder[1]
        #expect(scan.beginCleaning() != nil)
        scan.startCleaning(whole)
        scan.startCleaning(parts, kilobytes: 5)
        #expect(try #require(scan.rows[whole]?.share).isWhole)
        #expect(try #require(scan.rows[parts]?.share).taking == 5)
        scan.finishCleaning(whole, outcome: nil)
        #expect(try #require(scan.rows[whole]).share == nil, "nothing went")
        scan.endCleaning(warnings: [])
        #expect(scan.beginCleaning() != nil)
        #expect(scan.rows.values.allSatisfy { $0.share == nil })
        scan.endCleaning(warnings: [])
    }
}
