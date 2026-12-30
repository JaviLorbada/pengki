@testable import PengkiApp

extension MenuBarViewModel {
    /// On fakes, except for those a test hands it.
    convenience init(
        scan: FakeScanning = FakeScanning(),
        results: FakeScanResults = FakeScanResults(),
        cleaning: FakePanelCleaning = FakePanelCleaning(),
        apps: FakeRunningApps = FakeRunningApps(),
        window: FakeNavigation = FakeNavigation(),
        preferences: Preferences = Preferences(storage: InMemoryPreferencesStore()),
        updates: FakeUpdateChecking = FakeUpdateChecking(),
        app: FakeActivator = FakeActivator(),
    ) {
        self.init(
            scan: scan as any Scanning,
            results: results as any ScanResults,
            cleaning: cleaning as any PanelCleaning,
            apps: apps as any RunningApps,
            window: window as any Navigation,
            preferences: preferences,
            updates: updates as any UpdateChecking,
            app: app as any AppActivating,
        )
    }
}
