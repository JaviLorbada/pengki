import AppKit

/// The app as `NSApplication` brings it to the front, and quits it as
/// choosing Quit would.
@MainActor
struct ApplicationActivator: AppActivating {
    func activate() {
        NSApplication.shared.activate()
    }

    /// From the run loop, not from the task that may ask: a quit that is
    /// held back waits inside `terminate`, and would hold up the main queue,
    /// and with it what it waits for.
    func terminate() {
        RunLoop.main.perform(inModes: [.common]) {
            MainActor.assumeIsolated {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    /// The answer to the `.terminateLater` the app delegate gave.
    func resumeQuit() {
        NSApplication.shared.reply(toApplicationShouldTerminate: true)
    }
}
