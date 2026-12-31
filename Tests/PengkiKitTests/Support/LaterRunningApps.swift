import Synchronization
@testable import PengkiKit

/// An app someone opens after the first `looks` checks for it.
final class LaterRunningApps: RunningAppsChecking {
    private let app: DeveloperApp
    private let looksLeft: Mutex<Int>

    init(_ app: DeveloperApp, afterLooks looks: Int = 1) {
        self.app = app
        self.looksLeft = Mutex(looks)
    }

    func isRunning(_ app: DeveloperApp) async -> Bool {
        guard app == self.app else {
            return false
        }

        return self.looksLeft.withLock { left in
            left -= 1
            return left < 0
        }
    }
}
