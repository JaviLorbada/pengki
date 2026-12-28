import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Opening one of the biggest things")
struct BiggestThingsOpeningTests {
    @Test
    func `each opens selected on its own screen`() throws {
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        let agent = AgentTool(name: "Atlas", parts: [
            AgentPart(kind: .history, paths: [], kilobytes: 9000),
            AgentPart(kind: .caches, paths: [], kilobytes: 10),
        ])
        app.scan.showListings(extras: sampleExtras, android: sampleAndroid, agents: [agent])
        let system = try #require(sampleAndroid.systemImages.last)

        app.biggestThings.onOpen?(.item(.npmCache, nil))
        #expect(app.overview.selection == .npmCache)
        app.biggestThings.onOpen?(.xcode(path: sampleExtras.xcodes[1].path))
        #expect(app.xcodes.current == sampleExtras.xcodes[1])
        app.biggestThings.onOpen?(.runtime(id: sampleExtras.runtimes[2].id))
        #expect(app.runtimes.current == sampleExtras.runtimes[2])
        app.biggestThings.onOpen?(.simulator(id: sampleSimulators[4].id))
        #expect(app.simulators.current == sampleSimulators[4])
        app.biggestThings.onOpen?(.worktree(path: sampleWorktrees[3].path))
        #expect(app.worktrees.current == sampleWorktrees[3])
        app.window.show(.androidSDK)
        app.biggestThings.onOpen?(.android(.androidSDK, path: system.path))
        #expect(app.android.current == system)
        app.window.show(.agentTool("Atlas"))
        app.biggestThings.onOpen?(.agent(tool: "Atlas", .caches))
        #expect(app.agents.current?.kind == .caches)
    }

    @Test
    func `one no longer listed leaves its screen's selection alone`() {
        let app = FakeApp().app(extras: sampleExtras)
        app.xcodes.select(sampleExtras.xcodes[1])
        app.biggestThings.onOpen?(.xcode(path: "/Applications/Gone.app"))
        #expect(app.xcodes.current == sampleExtras.xcodes[1])
    }

    @Test
    func `an item Settings has since left out of the scan leaves the Overview's selection alone`() {
        let fake = FakeApp()
        Preferences(storage: fake.storage).skippedItems = [.homebrew]
        let app = fake.app()
        app.overview.select(.npmCache)
        app.biggestThings.onOpen?(.item(.homebrew, nil))
        #expect(app.overview.selection == .npmCache)
    }
}
