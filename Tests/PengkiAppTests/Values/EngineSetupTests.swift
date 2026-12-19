import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Setting up the engine")
struct EngineSetupTests {
    @Test
    func `the engine leaves out what the preferences skip, and what PENGKI_SKIP names in a development build`() {
        let fake = FakeApp()
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        preferences.skippedItems = [.homebrew]
        var environment = fake.environment()
        environment["PENGKI_SKIP"] = "npm-cache"
        let setup = EngineSetup(
            preferences: preferences,
            environment: environment,
            dependencies: Dependencies(tools: .unavailable),
        )
        #expect(setup.engine?.config.skipped == [.homebrew, .npmCache])
        #expect(setup.startupError == nil)
    }

    @Test
    func `a home that can't be scanned gives no engine, and says why`() {
        let setup = EngineSetup(
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            environment: ["HOME": "/"],
            dependencies: Dependencies(tools: .unavailable),
        )
        #expect(setup.engine == nil)
        #expect(setup.startupError == PreflightError.badHome.description)
    }
}
