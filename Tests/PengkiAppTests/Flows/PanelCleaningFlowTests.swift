import CoreGraphics
import Foundation
import PengkiKit
import SwiftUI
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

    @Test(.enabled("Reduce Motion is off: with it on, a piece fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `its clean is felt while the panel is open, and doesn't start over when it opens again`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let panel = MenuBarPanelView().environment(models: app).environment(\.appearsActive, true)
        let open = DrawnView(panel, width: 328, height: 480)
        await app.menuBar.clean()
        await Condition { self.fake.trackpad.ticks > 0 }.met()
        // The bites a clean got ahead by all go in within less than this.
        try? await Task.sleep(for: .seconds(1.5))
        let ticks = self.fake.trackpad.ticks
        let again = DrawnView(panel, width: 328, height: 480)
        try? await Task.sleep(for: .seconds(1))
        #expect(self.fake.trackpad.ticks == ticks)
        _ = (open, again)
    }

    @Test(arguments: [PanelQuestion.keptCommits, .keptUnread])
    func `a cache that may hold a worktree's commits is bitten only after a yes, and never after Cancel`(
        question: PanelQuestion,
    ) async throws {
        self.fake.writeFourItems()
        let clone = "Library/Caches/org.swift.swiftpm/repositories/tool"
        try await self.addClone(at: "\(self.fake.home.path)/\(clone)")
        let worktrees = "\(clone)/worktrees"
        let permit = { (folder: String, permissions: Int) in
            try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: folder)
        }
        if question == .keptUnread {
            try permit("\(self.fake.home.path)/\(worktrees)", 0)
        }
        let app = await self.fake.scannedApp()
        #expect(app.menuBar.note == question.line)
        let panel = DrawnView(
            MenuBarPanelView().environment(models: app).environment(\.appearsActive, true),
            width: 328,
            height: 480,
        )

        await app.menuBar.clean()
        await Condition { app.cleaning.pendingClean != nil }.met()
        #expect(app.menuBar.meal.bites.isEmpty, "nothing goes while it asks")
        app.cleaning.dismissPendingClean()
        try await Task.sleep(for: .milliseconds(500))
        #expect(app.menuBar.meal.bites.isEmpty)
        #expect(self.fake.trackpad.ticks == 0)

        await app.menuBar.clean()
        await Condition { app.cleaning.pendingClean != nil }.met()
        #expect(app.menuBar.meal.bites.isEmpty)
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        await Condition { app.scan.rows[.swiftpmCache]?.canPutBack == true && !app.scan.isCleaning }.met()
        #expect(app.menuBar.meal.bites.count == 3)
        await Condition { self.fake.trackpad.ticks > 0 || Motion.reduced }.met()
        if question == .keptUnread {
            let trash = "\(self.fake.home.root)/Trash/org.swift.swiftpm"
            try permit("\(trash)/repositories/tool/worktrees", 0o755)
        }
        _ = panel
    }

    /// A clone as SwiftPM keeps it, with a worktree someone made from it.
    private func addClone(at path: String) async throws {
        let runner = LiveProcessRunner(environment: self.fake.environment())
        let home = self.fake.home.path
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false"]
        for arguments in [
            ["init", "-q", "-b", "main", "\(home)/Tool"],
            ["-C", "\(home)/Tool", "commit", "-q", "--allow-empty", "-m", "First"],
            ["clone", "-q", "--mirror", "\(home)/Tool", path],
            ["-C", path, "worktree", "add", "-q", "-b", "fix", "\(home)/Fix"],
        ] {
            let output = await runner.run("git", identity + arguments)
            try #require(output?.succeeded == true)
        }
    }
}
