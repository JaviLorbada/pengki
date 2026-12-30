import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A folder of Gradle's to the Trash and back, on a fake home.
@MainActor
@Suite("A Gradle folder to the Trash and back")
struct GradleFolderFlowTests {
    private let fake = FakeApp()

    /// The app on Gradle's screen, with caches larger than the wrapper's.
    private func app() async -> AppCoordinator {
        self.fake.write(256, to: ".gradle/caches/modules-2")
        self.fake.write(64, to: ".gradle/wrapper/dists/gradle-9.6.1-bin")
        let app = await self.fake.scannedApp()
        app.window.show(.gradleCaches)
        return app
    }

    private func isThere(_ folder: String) -> Bool {
        FileManager.default.fileExists(atPath: "\(self.fake.home.path)/.gradle/\(folder)")
    }

    private func remove(_ entry: AndroidEntry, in app: AppCoordinator) async throws {
        await app.android.askToRemove(entry)
        try await app.android.remove(#require(app.android.removal.pending))
    }

    @Test
    func `it leaves the list, and comes back to it and to its place`() async throws {
        let app = await self.app()
        let entries = app.android.entries
        try #require(entries.map(\.detail) == ["caches", "9.6.1"])
        try await self.remove(entries[0], in: app)
        #expect(!self.isThere("caches") && self.isThere("wrapper"))
        #expect(app.android.entries == [entries[1]])
        #expect(app.android.problem == nil)

        await app.android.putBack()
        #expect(self.isThere("caches/modules-2/blob"))
        #expect(app.android.entries == entries)
        #expect(app.android.trashedText == nil)
    }

    @Test
    func `one moved twice comes back as it was last, and the older stays in the Trash`() async throws {
        let app = await self.app()
        let first = app.android.entries[0]
        try await self.remove(first, in: app)
        self.fake.write(512, to: ".gradle/caches/new")
        await app.scan.scanAndWait()
        try await self.remove(#require(app.android.entries.first { $0.detail == "caches" }), in: app)

        await app.android.putBack()
        #expect(self.isThere("caches/new") && !self.isThere("caches/modules-2"))
        #expect(app.android.trashed.map(\.entry) == [first])
        #expect(app.android.problem?.contains("Something new is in the same place") == true)
        #expect(FileManager.default.fileExists(atPath: "\(self.fake.home.root)/Trash/caches/modules-2/blob"))
    }

    @Test
    func `marking and cleaning everything leaves it alone`() async {
        let app = await self.app()
        self.fake.write(64, to: ".npm/_cacache")
        await app.scan.scanAndWait()
        await app.cleaning.requestClean(Item.allCases)
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
        #expect(self.isThere("caches/modules-2/blob") && self.isThere("wrapper"))
    }

    @Test
    func `nothing goes while something else is removed, and it says so`() async throws {
        let app = await self.app()
        let entry = app.android.entries[0]
        await app.android.askToRemove(entry)
        let question = try #require(app.android.removal.pending)
        _ = await app.scan.changeAndroid { _, _ in
            await app.android.remove(question)
        }
        #expect(app.android.problem?.contains("was busy") == true)
        #expect(self.isThere("caches"))
        #expect(app.android.entries.contains(entry))
    }

    @Test
    func `the next launch lists what is left, and what came back`() async throws {
        self.fake.write(64, to: ".gradle/caches")
        var tools = Tools.unavailable
        tools.trash = FolderTrash(folder: "\(self.fake.home.root)/Trash")
        let store = InMemoryScanStore()
        let scan = self.fake.scanModel(store: store, dependencies: Dependencies(tools: tools))
        await scan.scanAndWait()
        let entry = try #require(scan.android?.gradleCaches.first)
        guard case let .moved(removed) = await scan.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.fake.scanModel(store: store).android?.gradleCaches == [])
        var trashed = [TrashedEntry(entry: entry, removed: removed)]
        _ = await scan.putBack(&trashed)
        #expect(self.fake.scanModel(store: store).android?.gradleCaches == [entry])
    }
}
