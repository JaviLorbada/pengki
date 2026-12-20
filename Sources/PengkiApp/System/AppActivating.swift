/// Pengki itself: brought to the front, or quit. Live, `NSApplication`
/// does it; tests keep what was asked, so none activates or quits the test
/// runner.
@MainActor
protocol AppActivating {
    func activate()
    func terminate()
    /// Lets a quit the app held back go ahead.
    func resumeQuit()
}
