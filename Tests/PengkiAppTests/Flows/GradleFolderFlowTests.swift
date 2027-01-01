import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A folder of Gradle's to the Trash and back, on a fake home.
@MainActor
@Suite("A Gradle folder to the Trash and back")
struct GradleFolderFlowTests {
    private let fake = FakeApp()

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
        _ = await scan.putBack([TrashedEntry(entry: entry, removed: removed)])
        #expect(self.fake.scanModel(store: store).android?.gradleCaches == [entry])
    }
}
