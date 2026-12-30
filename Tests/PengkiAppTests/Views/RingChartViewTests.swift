import Foundation
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The ring, drawn from the real models on a fake home, when something starts
/// before it has closed up after a clean. Charts used to crash in both.
@MainActor
@Suite("Ring still closing up")
struct RingChartViewTests {
    private let fake = FakeApp()

    @Test
    func `a scan can start while the emptied ring closes up`() async {
        self.fake.write(64, to: ".npm/_cacache")
        let app = await self.fake.scannedApp()
        let ring = self.ring(of: app)
        await self.cleanNpmCache(in: app)
        _ = ring.all

        await app.scan.scanAndWait()
        await self.draw(ring, for: .milliseconds(600))
        #expect(app.scan.tally.reclaimableKilobytes == 0)
    }

    @Test
    func `another clean can start while the ring closes up around what stays of an item`() async throws {
        let projects = "\(self.fake.home.path)/Workspace"
        self.fake.write(64, to: ".npm/_cacache")
        for (name, kilobytes) in [("web", 256), ("docs", 64)] {
            self.fake.write(kilobytes, to: "Workspace/\(name)/node_modules/react")
            FileManager.default.createFile(atPath: "\(projects)/\(name)/package.json", contents: Data())
        }
        let app = await self.fake.scannedApp(projectFolders: projects)
        let result = try #require(app.scan.rows[.nodeModules]?.result)
        let web = try ItemPart.folder(#require(result.paths.first { $0.hasSuffix("/web/node_modules") }))
        let ring = self.ring(of: app)
        await self.draw(ring, for: .milliseconds(600))

        app.marks.setMarked(web, of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition { app.cleaning.trashedThisSession > 0 && !app.scan.isCleaning }.met()
        await self.draw(ring, for: .milliseconds(200))

        await self.cleanNpmCache(in: app)
        await self.draw(ring, for: .milliseconds(600))
        #expect(app.scan.rows[.nodeModules]?.result == result.removing([web]))
    }

    private func ring(of app: AppCoordinator) -> AccessibilityTree {
        AccessibilityTree(
            RingChartView(contrast: ChartContrast(.standard)).environment(models: app),
            width: 700,
            height: 300,
        )
    }

    private func cleanNpmCache(in app: AppCoordinator) async {
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
    }

    /// Lays the ring out about every frame, as a window on screen does.
    private func draw(_ ring: AccessibilityTree, for duration: Duration) async {
        let end = ContinuousClock.now + duration
        while ContinuousClock.now < end {
            _ = ring.all
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}
