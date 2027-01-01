import CoreGraphics
import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A clean from the menu bar panel, with the real models on a fake home whose
/// Trash is a folder too.
@MainActor
@Suite("Cleaning from the menu bar panel, end to end")
struct PanelCleaningFlowTests {
    private let fake = FakeApp()

    @Test
    func `it moves the ticked caches to the Trash with no window, though the window's toggle deletes`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        app.cleaning.moveToTrash = false
        #expect(app.menuBar.caches.ticked == [.xcode, .swiftPackages, .otherTools])
        await app.menuBar.clean()
        #expect(app.window.openRequests == 0)
        let library = "\(self.fake.home.path)/Library"
        #expect(!FileManager.default.fileExists(atPath: "\(library)/Developer/Xcode/DerivedData/Atlas-abc"))
        #expect(!FileManager.default.fileExists(atPath: "\(library)/Caches/org.swift.swiftpm"))
        #expect(FileManager.default.fileExists(atPath: "\(self.fake.home.path)/.npm/_cacache"))
        #expect(app.scan.rows.values.count(where: \.canPutBack) == 3)
        #expect(app.cleaning.deletedThisSession == 0)
    }

    @Test
    func `with Xcode open it asks in the window, which doesn't scan over the question or the clean`() async throws {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp(apps: FakeDeveloperApps(running: [.xcode]))
        await app.runningApps.refresh()
        app.cleaning.moveToTrash = false
        await app.menuBar.clean()
        #expect(app.window.openRequests == 1)
        let later = Date().addingTimeInterval(2 * 3600)
        await app.windowAppeared(now: later)
        #expect(!app.scan.isScanning, "a scan would take the rows the question is about")

        try await app.cleaning.quitAppsAndClean(#require(app.cleaning.pendingClean))
        await Condition { app.scan.rows[.derivedData]?.canPutBack == true && !app.scan.isCleaning }.met()
        await app.windowAppeared(now: later)
        #expect(app.scan.isScanning)
        app.scan.stopScan()
    }

    @Test
    func `the panel then says what went and puts it back, in the same height`() async throws {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let panel = AccessibilityTree(MenuBarPanelView().environment(models: app), width: 328, height: 440)
        let texts = { panel.all.map { $0.label.isEmpty ? $0.value : $0.label } }
        // From the volume's name, the first row, to Quit, the last.
        let height = { () -> CGFloat? in
            let frames = panel.all.filter { $0.role != "AXGroup" }.map(\.frame)
            return frames.first.flatMap { top in frames.last.map { top.minY - $0.minY } }
        }
        let before = try #require(height())
        let title = app.menuBar.cleanTitle
        #expect(texts().contains(title))

        await app.menuBar.clean()
        #expect(texts().contains("Xcode, Cleaned"))
        #expect(texts().contains(title.replacing("Clean ", with: "") + " is in the Trash."))
        #expect(!texts().contains { $0.hasPrefix("Clean ") })
        #expect(height() == before, "nothing under the caches moves")

        try #require(panel.all.first { $0.label == "Put Back" }).press()
        await Condition { app.scan.rows.values.allSatisfy { $0.state == .measured } }.met()
        #expect(FileManager.default.fileExists(atPath: "\(self.fake.home.path)/Library/Caches/org.swift.swiftpm/blob"))
        await Condition { !app.menuBar.offersPutBack }.met()
        #expect(texts().contains(title))
    }

    @Test
    func `what the window cleans after a new scan isn't the panel's to put back`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        await app.menuBar.clean()
        await Condition { app.menuBar.offersPutBack && !app.scan.isCleaning }.met()

        self.fake.writeFourItems()
        await app.scan.scanAndWait()
        await app.cleaning.requestClean([.derivedData])
        await Condition { app.scan.rows[.derivedData]?.canPutBack == true && !app.scan.isCleaning }.met()
        #expect(!app.menuBar.offersPutBack)
    }

    @Test(arguments: [false, true])
    func `its clean and its Put Back are written down as the window's are, also after a question`(
        asks: Bool,
    ) async throws {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp(apps: FakeDeveloperApps(running: asks ? [.xcode] : []))
        app.cleaning.moveToTrash = false
        await app.runningApps.refresh()
        await app.menuBar.clean()
        if asks {
            try await app.cleaning.quitAppsAndClean(#require(app.cleaning.pendingClean))
        }
        await Condition { self.fake.record.lines.count == 3 && app.menuBar.canPutBack }.met()
        let kilobytes = self.fake.record.lines.compactMap(\.kilobytes)
        #expect(kilobytes.count == 3)

        await app.menuBar.putBack()
        await Condition { self.fake.record.lines.count == 6 }.met()
        let lines = self.fake.record.lines
        #expect(lines.allSatisfy { $0.to == .trash && $0.by == .app })
        #expect(lines.reduce(0) { $0 + ($1.change ?? 0) } == 0)
        #expect(Set(lines.prefix(3).map(\.item)) == Set(lines.suffix(3).map(\.item)))
    }

    @Test
    func `what it cleans shows on the Cleaned screen, and what it puts back doesn't count there`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let cleaned = { app.cleaned.summary?.figures() }
        let ticked = app.menuBar.caches.kilobytes
        await app.menuBar.clean()
        await Condition { self.fake.record.lines.count == 3 && cleaned()?.caches.count == 3 }.met()
        #expect(cleaned()?.number == SizeText.of(kilobytes: ticked))
        #expect(app.cleaned.subtitle == "Some may still be in the Trash.")

        await app.menuBar.putBack()
        await Condition { self.fake.record.lines.count == 6 && cleaned()?.isNothing == true }.met()
        #expect(cleaned()?.caches.isEmpty == true)
    }

    @Test(arguments: [false, true])
    func `what it asked about and didn't clean isn't its to put back once the window cleans it`(
        cleansOthers: Bool,
    ) async throws {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp(apps: FakeDeveloperApps(running: [.xcode]))
        await app.runningApps.refresh()
        await app.menuBar.clean()
        let pending = try #require(app.cleaning.pendingClean)
        if cleansOthers {
            app.cleaning.cleanSkippingXcodeItems(pending)
            await Condition { app.menuBar.canPutBack }.met()
        } else {
            app.cleaning.dismissPendingClean()
        }

        let item = cleansOthers ? Item.derivedData : .swiftpmCache
        await app.cleaning.requestClean([item])
        if let quit = app.cleaning.pendingClean {
            await app.cleaning.quitAppsAndClean(quit)
        }
        await Condition { app.scan.rows[item]?.canPutBack == true && !app.scan.isCleaning }.met()
        #expect(app.menuBar.offersPutBack == cleansOthers)
        await app.menuBar.putBack()
        #expect(app.scan.rows[item]?.canPutBack == true, "the window's stays in the Trash")
    }
}
