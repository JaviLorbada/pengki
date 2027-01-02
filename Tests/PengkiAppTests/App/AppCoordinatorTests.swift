import Foundation
import Synchronization
import Testing
@testable import PengkiApp
@testable import PengkiKit

/// The coordinator builds the real models and wires one's events to the
/// others, so its tests build the whole app on a fake home and check that
/// wiring. Each model's own behaviour is tested in its own file, with fakes.
@MainActor
@Suite("Coordinator")
struct AppCoordinatorTests {
    @Test
    func `a finished scan ticks nothing and selects the biggest`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        #expect(app.scan.tally.live.count == 4)
        #expect(app.marks.marked.isEmpty)
        #expect(app.overview.selection == .derivedData)
    }

    @Test
    func `a new scan starts with nothing ticked`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        app.marks.markAll(in: nil)
        app.scan.scan()
        #expect(app.marks.marked.isEmpty)
        app.scan.stopScan()
    }

    @Test
    func `a folder that went along with a big thing isn't ticked any more, and the others still are`() async throws {
        let fake = FakeApp()
        let work = "\(fake.home.path)/Work"
        for package in ["Trip", "Other"] {
            fake.write(200, to: "Work/\(package)/.build")
            FileManager.default.createFile(atPath: "\(work)/\(package)/Package.swift", contents: Data())
        }
        fake.write(100, to: ".npm/_cacache")
        let app = await fake.scannedApp(projectFolders: work)
        let home = try #require(app.scan.policy).homeReal
        let other = ItemPart.folder("\(home)/Work/Other/.build")
        app.marks.setMarked(.folder("\(home)/Work/Trip/.build"), of: .swiftpmBuilds, true)
        app.marks.setMarked(other, of: .swiftpmBuilds, true)
        app.marks.markAll(in: nil)

        func move(_ folder: String, to place: String) async -> Bool {
            await app.scan.change(app.scan.listed(inside: folder)) { _ in
                (try? FileManager.default.moveItem(atPath: folder, toPath: place)) != nil
            }
        }
        #expect(await move("\(home)/Work/Trip", to: "\(fake.home.root)/Trip"))
        #expect(app.marks.markedParts(of: .swiftpmBuilds) == [other])
        #expect(app.marks.marked == [.swiftpmBuilds, .npmCache])

        #expect(await move("\(home)/.npm", to: "\(fake.home.root)/npm"))
        #expect(app.marks.marked == [.swiftpmBuilds], "nothing of npm's is left to clean")
        #expect(app.marks.markedParts(of: .swiftpmBuilds) == [other], "it wasn't in that one")
    }

    @Test
    func `a new scan makes the look for what else is big due again`() async {
        let fake = FakeApp()
        let app = fake.scanningApp()
        app.largeThings.look(besides: [])
        await Condition { app.largeThings.look == .ended }.met()
        await app.scan.scanAndWait()
        #expect(app.largeThings.look == .due)
    }

    @Test
    func `quitting stops a scan first, and goes ahead once it has stopped`() async {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = fake.scanningApp()
        #expect(app.quit.requested(bySystem: false) == .now, "nothing runs, so it quits at once")

        app.scan.scan()
        #expect(app.quit.requested(bySystem: false) == .later)
        await app.quit.held?.value
        #expect(fake.activator.resumedQuits == 1)
        await Condition { !app.scan.isScanTaskRunning }.met()
        #expect(!app.scan.isScanning)
    }

    @Test
    func `cleaning starts out the way the preferences say`() {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.moveToTrash)
        #expect(!fake.app().cleaning.moveToTrash)
    }

    @Test
    func `the app updates itself only with the updater it is handed, and a test's never checks`() {
        let fake = FakeApp()
        #expect(!fake.app().updates.isAvailable)

        let updater = FakeUpdater()
        let app = fake.app(updater: updater)
        #expect(app.updates.isAvailable)
        app.updates.checkForUpdates()
        #expect(updater.checks == 1)
    }

    @Test
    func `Settings turns Open at login on through the login item it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        app.settings.setOpensAtLogin(true)
        #expect(fake.loginItem.asked == [true])
        #expect(app.settings.opensAtLogin)
    }

    @Test
    func `a launch the person started brings the app to the front, in the Dock`() {
        let fake = FakeApp()
        fake.app().launched(atLogin: false)
        #expect(fake.dockIcon.changes == [true])
        #expect(fake.activator.activations == 1)
    }

    @Test
    func `a launch at login leaves the front to the app in use, and the Dock with Show in Dock off`() {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.showInDock)
        fake.app().launched(atLogin: true)
        #expect(fake.dockIcon.changes == [false])
        #expect(fake.activator.activations == 0)
    }

    @Test
    func `launching a copy still called DevSweep.app renames it and quits for the renamed one`() {
        let fake = FakeApp(bundleName: "DevSweep.app")
        fake.app().launched(atLogin: false)
        #expect(fake.bundle.relaunches.map(\.url.lastPathComponent) == ["Pengki.app"])
        #expect(fake.activator.terminated)
        #expect(fake.activator.activations == 0)
        #expect(fake.dockIcon.changes.isEmpty)
    }

    @Test
    func `a copy still called DevSweep.app, opened at login, reopens the renamed one in the background`() {
        let fake = FakeApp(bundleName: "DevSweep.app")
        fake.app().launched(atLogin: true)
        #expect(fake.bundle.relaunches.map(\.arguments) == [[AppRenameModel.launchedAtLoginArgument]])
        #expect(fake.bundle.relaunches.map(\.inBackground) == [true])
        #expect(fake.activator.terminated)
    }

    @Test
    func `a copy opened in place of a launch at login launches as at login, then opens its window as usual`() {
        let fake = FakeApp(arguments: [AppRenameModel.launchedAtLoginArgument])
        fake.storage.set(false, forKey: Preferences.Key.showInDock)
        let app = fake.app()
        #expect(!app.opensWindowAtLaunch)
        app.launched(atLogin: false)
        #expect(fake.dockIcon.changes == [false])
        #expect(fake.activator.activations == 0)
        #expect(app.opensWindowAtLaunch)
    }

    @Test
    func `the menu bar panel scans the app's scan, and quits through the activator it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        app.menuBar.scanNow()
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        app.menuBar.quit()
        #expect(fake.activator.terminated)
    }

    @Test
    func `switching Spaces closes the menu bar panel, through the Spaces it is handed`() {
        let fake = FakeApp()
        let app = fake.app()
        #expect(app.menuBar.closeRequests == 0)
        fake.spaces.change()
        #expect(app.menuBar.closeRequests == 1)
    }

    @Test
    func `the daily scan waits while a clean's question is open`() async {
        let fake = FakeApp()
        fake.write(64, to: "Library/Developer/Xcode/DerivedData/Atlas-abc")
        let app = await fake.scannedApp(apps: FakeDeveloperApps(running: [.xcode]))
        await app.cleaning.requestClean([.derivedData])
        #expect(app.cleaning.pendingClean != nil)

        let tomorrow = Date().addingTimeInterval(25 * 3600)
        app.tick(now: tomorrow)
        #expect(!app.scan.isScanning)
        app.cleaning.dismissPendingClean()
        app.tick(now: tomorrow)
        #expect(app.scan.isScanning)
        app.scan.stopScan()
    }

    @Test
    func `A tick a day after the last scan starts the next one, and a small change posts nothing`() async {
        let fake = FakeApp()
        fake.write(64, to: "Library/Developer/Xcode/DerivedData/App-abc")
        let app = fake.scanningApp()
        await app.scan.scanAndWait()
        #expect(!app.scan.isScanning)

        app.tick(now: Date().addingTimeInterval(3600))
        #expect(!app.scan.isScanning)
        app.tick(now: Date().addingTimeInterval(25 * 3600))
        #expect(app.scan.isScanning)
        app.scan.stopScan()
        #expect(fake.notifier.posted.withLock { $0 }.isEmpty)
    }

    @Test
    func `DerivedData that grows back after a clean counts as growth, and posts a notification`() async throws {
        let fake = FakeApp()
        let derivedData = "Library/Developer/Xcode/DerivedData/App-abc"
        // Just over 1 GB in copies of one file, which share its blocks on disk.
        let build = {
            let folder = fake.write(64 * 1024, to: derivedData)
            for copy in 1...16 {
                try FileManager.default.copyItem(atPath: "\(folder)/blob", toPath: "\(folder)/blob-\(copy)")
            }
        }
        try build()
        let app = await fake.scannedApp()
        app.preferences.derivedDataGrowthGigabytes = 1
        await app.cleaning.requestClean([.derivedData])
        await Condition { app.scan.rows[.derivedData]?.state == .cleaned && !app.scan.isCleaning }.met()

        try build()
        await app.scan.scanAndWait()
        await Condition { !fake.notifier.posted.withLock { $0 }.isEmpty }.met()
        #expect(fake.notifier.posted.withLock { $0 } == ["DerivedData grew by 1.1 GB"])
    }

    @Test
    func `a day after the last launch's scan, a tick scans with no window, and a stopped scan counts`() async throws {
        let fake = FakeApp()
        let now = Date()
        let app = try fake.relaunchedApp(lastScan: now.addingTimeInterval(-25 * 3600))
        app.tick(now: now)
        #expect(app.scan.isScanning)

        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()
        app.tick(now: now)
        #expect(!app.scan.isScanning)
    }

    @Test
    func `the daily scan runs at a low priority to its end, and a scan asked for after it doesn't`() async throws {
        let fake = FakeApp()
        let runner = WaitingRunner()
        var tools = Tools.unavailable
        // The simulators hold the scan, however long it takes: Homebrew would for a minute.
        tools.simctl = LiveSimctlClient(runner: runner)
        let now = Date()
        let app = try fake.relaunchedApp(
            lastScan: now.addingTimeInterval(-25 * 3600),
            dependencies: Dependencies(tools: tools),
        )
        app.tick(now: now)
        await Condition { !runner.started.isEmpty }.met()
        // What opening the window or Scan does meanwhile: the same scan carries on.
        app.scan.scan()
        #expect(app.scan.isScanning)
        #expect(runner.priorities.allSatisfy { $0 == .utility })

        app.scan.stopScan()
        await Condition { !app.scan.isScanTaskRunning }.met()
        let daily = runner.priorities.count
        app.scan.scan()
        await Condition { runner.priorities.count > daily }.met()
        #expect(runner.priorities.dropFirst(daily).allSatisfy { $0 == .userInitiated })
        app.scan.stopScan()
    }
}
