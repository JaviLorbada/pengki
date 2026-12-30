@testable import PengkiApp

/// A scan as quitting sees it. One that never ends waits until its task is
/// cancelled, as for a tool that ignores being asked to stop.
@MainActor
final class FakeScanStopping: ScanStopping {
    var isScanTaskRunning = false
    var neverEnds = false
    private(set) var stops = 0

    func stopForQuit() async {
        self.stops += 1
        while self.neverEnds, !Task.isCancelled {
            await Task.yield()
        }
    }
}
