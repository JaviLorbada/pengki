import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// The fake home is the account's own here, as Pengki Dev finds a real one.
@MainActor
@Suite("Pengki Dev in the account's own home, end to end")
struct ProtectedHomeFlowTests {
    @Test
    func `it starts with the Trash, whatever was saved, and still deletes when chosen and answered`(
    ) async throws {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.moveToTrash)
        let cache = fake.write(64, to: ".npm/_cacache")
        let app = await fake.scannedApp(isAccountHome: true)
        #expect(app.cleaning.moveToTrash)
        #expect(app.preferences.moveToTrash, "Settings says the same")
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned }.met()
        await app.cleaning.putBack(.npmCache)
        #expect(FileManager.default.fileExists(atPath: "\(cache)/blob"))

        app.cleaning.moveToTrash = false
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.cleaning.pendingClean != nil }.met()
        #expect(FileManager.default.fileExists(atPath: cache), "nothing goes before the answer")
        try await app.cleaning.confirmClean(#require(app.cleaning.pendingClean))
        #expect(!FileManager.default.fileExists(atPath: cache))
        #expect(app.cleaning.deletedThisSession > 0)
    }

    @Test
    func `with the home out of reach as it starts, it still has the Trash once a scan finds it`() async throws {
        let fake = FakeApp()
        fake.storage.set(false, forKey: Preferences.Key.moveToTrash)
        try FileManager.default.removeItem(atPath: fake.home.path)
        let app = await fake.scannedApp(isAccountHome: true)
        #expect(app.scan.engine == nil)

        fake.write(64, to: ".npm/_cacache")
        await app.scan.scanAndWait()
        #expect(app.scan.developmentNote != nil)
        #expect(app.scan.rows[.npmCache]?.isLive == true)
        #expect(app.cleaning.moveToTrash)

        app.cleaning.moveToTrash = false
        await app.scan.scanAndWait()
        #expect(!app.cleaning.moveToTrash, "what was chosen since stays")
    }
}
