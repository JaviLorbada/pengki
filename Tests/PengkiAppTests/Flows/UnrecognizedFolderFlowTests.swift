import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Folders in a custom DerivedData location that Xcode didn't make, with the
/// real models and the kit on a fake home.
@MainActor
@Suite("Folders Xcode didn't make, end to end")
struct UnrecognizedFolderFlowTests {
    private let fake = FakeApp()

    private func scannedApp() async -> AppCoordinator {
        self.fake.write(64, to: "Developer/ModuleCache.noindex")
        self.fake.write(32, to: "Developer/Notes")
        self.fake.write(32, to: "Developer/Work/client/.git")
        return await self.fake.scannedApp(derivedData: "\(self.fake.home.path)/Developer")
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: "\(self.fake.home.path)/Developer/\(name)")
    }

    @Test
    func `cleaning everything marked, or every part, leaves them`() async {
        let app = await self.scannedApp()
        app.marks.markAll()
        await app.cleaning.requestClean(app.marks.markedRows.map(\.item))
        await Condition { app.scan.rows[.derivedData]?.state == .cleaned }.met()
        #expect(!self.exists("ModuleCache.noindex"))
        #expect(self.exists("Notes"))
        #expect(self.exists("Work"))
        #expect(app.scan.rows[.derivedData]?.result?.unrecognized?.count == 2)
    }

    @Test
    func `ticking one asks, says it holds a repository, trashes only it, and Put Back returns it`() async throws {
        let app = await self.scannedApp()
        app.cleaning.moveToTrash = false
        let work = try #require(app.scan.rows[.derivedData]?.result?.unrecognized?.last)
        app.marks.setMarked(work, of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.pendingClean != nil }.met()
        let pending = try #require(app.cleaning.pendingClean)
        #expect(pending.folders.map(\.repository) == [.found(itself: false, inside: ["client"])])

        await app.cleaning.confirmClean(pending)
        #expect(!self.exists("Work"))
        #expect(self.exists("Notes"))
        #expect(self.exists("ModuleCache.noindex"))
        #expect(app.scan.rows[.derivedData]?.isLive == true)

        await app.cleaning.putBackFolders(of: .derivedData)
        #expect(self.exists("Work/client/.git"))
        #expect(app.scan.rows[.derivedData]?.result?.unrecognized?.contains(work) == true)
    }
}
