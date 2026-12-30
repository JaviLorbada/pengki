/// A scan as quitting sees it: whether one runs, and stopping it.
///
/// `ScanModel` conforms. `QuitModel` takes it.
@MainActor
protocol ScanStopping: AnyObject {
    var isScanTaskRunning: Bool { get }
    /// Stops the scan, and returns once the tools it started have ended.
    func stopForQuit() async
}
