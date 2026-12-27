import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// The inspector's Put Back for a whole item and for parts of one, as
/// VoiceOver finds them, on a fake home where simctl is a fake too.
@MainActor
@Suite("Put Back's buttons")
struct PutBackButtonsTests {
    private let fake = FakeApp()
    private let tool = RuntimeRemovalRunner()

    @Test
    func `an item's Put Back waits while a runtime is being removed`() async throws {
        self.fake.write(64, to: ".npm/_cacache")
        let app = await self.scannedApp()
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()

        try await self.expectPutBackToWait(in: app, for: .npmCache)
    }

    @Test
    func `a Put Back for parts of an item waits while a runtime is being removed`() async throws {
        for name in ["web", "docs"] {
            self.fake.write(64, to: "Workspace/\(name)/node_modules/react")
            let project = "\(self.fake.home.path)/Workspace/\(name)"
            FileManager.default.createFile(atPath: "\(project)/package.json", contents: Data())
        }
        let app = await self.scannedApp()
        let web = try #require(app.scan.rows[.nodeModules]?.result?.paths.first { $0.hasSuffix("/web/node_modules") })
        app.marks.setMarked(.folder(web), of: .nodeModules, true)
        await app.cleaning.requestCleanParts(of: .nodeModules)
        await Condition { app.cleaning.lastPartsClean(of: .nodeModules) != nil && !app.scan.isCleaning }.met()

        try await self.expectPutBackToWait(in: app, for: .nodeModules)
    }

    private func scannedApp() async -> AppCoordinator {
        await self.fake.scannedApp(
            projectFolders: "\(self.fake.home.path)/Workspace",
            simctl: LiveSimctlClient(runner: self.tool),
        )
    }

    /// Off from the start of a removal to its end, and on before and after.
    private func expectPutBackToWait(in app: AppCoordinator, for item: Item) async throws {
        app.overview.select(item)
        let inspector = AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 1400)
        let isOn = { try #require(inspector.all.first { $0.label == "Put Back" }).isEnabled }
        #expect(try isOn())

        let completion = AsyncStream<Bool>.makeStream()
        self.tool.remove = {
            var results = completion.stream.makeAsyncIterator()
            return await results.next() ?? false
        }
        let removal = Task {
            await app.scan.removeRuntime(sampleExtras.runtimes[0])
        }
        await Condition { self.tool.removalCount == 1 }.met()
        #expect(try !isOn())

        completion.continuation.yield(false)
        completion.continuation.finish()
        _ = await removal.value
        #expect(try isOn())
    }
}
