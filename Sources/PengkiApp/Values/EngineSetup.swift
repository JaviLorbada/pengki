import PengkiKit

/// The engine a scan runs with, built from the preferences as they are when
/// it starts, or why there is none.
struct EngineSetup {
    let engine: Engine?
    let startupError: String?

    /// In a development build, `PENGKI_SKIP` leaves out more items.
    @MainActor
    init(preferences: Preferences, environment: [String: String], dependencies: Dependencies) {
        var config = preferences.scanConfig(environment: environment)
        #if DEBUG
        if let skip = environment["PENGKI_SKIP"], let items = try? ScanConfig.parseSkip(skip) {
            config.skipped.formUnion(items)
        }
        #endif
        do {
            self.engine = try Engine(config: config, dependencies: dependencies)
            self.startupError = nil
        } catch {
            self.engine = nil
            self.startupError = error.description
        }
    }
}
