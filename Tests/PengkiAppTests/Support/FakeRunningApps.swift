import PengkiKit
@testable import PengkiApp

/// Xcode and Simulator as the model sees them: open as a test says, and
/// quitting when asked unless `quits` is false. Quitting records what was asked.
@MainActor
final class FakeRunningApps: RunningApps {
    /// Settable, so a test can open Xcode between a question and its answer.
    var running: Set<DeveloperApp>
    var onRefresh: (() -> Void)?
    var onQuit: (() -> Void)?
    private(set) var askedToQuit: [[DeveloperApp]] = []
    private let quits: Bool

    init(_ running: Set<DeveloperApp> = [], quits: Bool = true) {
        self.running = running
        self.quits = quits
    }

    func refresh() async {
        self.onRefresh?()
    }

    func quit(_ apps: [DeveloperApp]) async -> Bool {
        self.askedToQuit.append(apps)
        self.onQuit?()
        if self.quits {
            self.running.subtract(apps)
        }
        return self.quits
    }
}
