import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Cleaning with one cache on show and more ticked in the others, through
/// the footer's own button and the real models, on a fake home.
@MainActor
@Suite("Cleaning one cache, end to end")
struct OneCacheFlowTests {
    private let fake = FakeApp()

    private func exists(_ folder: String) -> Bool {
        FileManager.default.fileExists(atPath: "\(self.fake.home.path)/\(folder)")
    }

    /// Scanned, with everything ticked: DerivedData, SwiftPM's cache, the
    /// tool caches and npm's.
    private func tickedApp() async -> AppCoordinator {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        app.marks.markAll(in: nil)
        return app
    }

    private func footer(of app: AppCoordinator) -> AccessibilityTree {
        AccessibilityTree(OverviewFooterView().environment(models: app), width: 900, height: 60)
    }

    @Test
    func `Clean takes what is ticked in the cache on show, and what is ticked elsewhere stays, ticked`() async throws {
        let app = await self.tickedApp()
        app.window.show(.cache(.npm))
        let button = try #require(self.footer(of: app).all.first { $0.label.hasPrefix("Clean") })
        button.press()
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
        #expect(!self.exists(".npm/_cacache"))
        #expect(self.exists("Library/Developer/Xcode/DerivedData/Atlas-abc"))
        #expect(self.exists("Library/Caches/org.swift.swiftpm"))
        #expect(self.exists("Library/Caches/CocoaPods"))
        #expect(app.marks.marked == [.derivedData, .swiftpmCache, .toolCaches])
    }

    @Test(arguments: [Screen.overview, .cache(.npm), .cache(.xcode), .cache(.homebrew)])
    func `the footer's count, size and button say what its Clean asks for`(_ screen: Screen) async throws {
        let app = await self.tickedApp()
        // Deleting for good asks first, so nothing goes.
        app.cleaning.moveToTrash = false
        app.window.show(screen)
        let tree = self.footer(of: app)
        let button = try #require(tree.all.first { $0.label.hasPrefix("Clean") })
        let ticked = app.marks.marked.filter { screen.family == nil || $0.family == screen.family }
        #expect(button.isEnabled == !ticked.isEmpty)
        guard !ticked.isEmpty else {
            #expect(tree.all.contains { $0.value == "Nothing marked · 4 in other caches" })
            return
        }

        button.press()
        await Condition { app.cleaning.pendingClean != nil }.met()
        let asked = try #require(app.cleaning.pendingClean).items
        #expect(Set(asked) == ticked)
        let size = SizeText.of(kilobytes: asked.reduce(0) { $0 + (app.scan.rows[$1]?.kilobytes ?? 0) })
        #expect(button.label == "Clean \(size)")
        let elsewhere = asked.count == 4 ? "" : " · \(4 - asked.count) in other caches"
        #expect(tree.all.contains { $0.value == "\(asked.count) marked, \(size)\(elsewhere)" })
    }

    @Test(arguments: [false, true])
    func `what a scan brings to an open cache stays selected through its clean, a stopped scan's too`(
        _ stopped: Bool,
    ) async {
        self.fake.writeFourItems()
        // Two versions, since the newest is kept: the old one is the next biggest.
        self.fake.write(64, to: "Library/Developer/Xcode/iOS DeviceSupport/iPhone17,1 27.0 (24A435)")
        self.fake.write(64, to: "Library/Developer/Xcode/iOS DeviceSupport/iPhone17,1 26.4 (23E244)")
        let app = await self.fake.scannedApp()
        app.preferences.skippedItems = Set(Family.xcode.items)
        await app.scan.scanAndWait()
        app.window.show(.cache(.xcode))
        app.overview.keepSelection()
        #expect(app.overview.selection == nil)
        app.preferences.skippedItems = []
        if stopped {
            // What the scan says as it stops, at a time the test can choose.
            let measured = app.scan.onItemsMeasured
            app.scan.onItemsMeasured = { _ in measured?(true) }
        }
        await app.scan.scanAndWait()
        #expect(app.overview.selection == .derivedData)
        #expect(app.scan.rows[.deviceSupport]?.isLive == true)
        await app.overview.clean([.derivedData])
        await Condition { app.scan.rows[.derivedData]?.state == .cleaned && !app.scan.isCleaning }.met()
        #expect(app.overview.selection == .derivedData, "its Put Back stays in the inspector")
    }
}
