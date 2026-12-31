@testable import PengkiApp

/// The apps that keep folders, by the folder.
struct FakeAppFinder: AppFinding {
    var apps: [String: KeepingApp] = [:]

    func app(keeping path: String) async -> KeepingApp? {
        self.apps[path]
    }
}
