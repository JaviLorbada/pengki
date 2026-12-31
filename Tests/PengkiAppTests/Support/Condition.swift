import Observation
import Testing

/// Something a test waits for while the app works in the background:
/// `await Condition { cleaning.pendingClean != nil }.met()`. It reads
/// observable state, so the wait wakes when that state changes, not on a timer.
@MainActor
struct Condition {
    let isMet: @MainActor () -> Bool

    init(_ isMet: @escaping @MainActor () -> Bool) {
        self.isMet = isMet
    }

    /// Waits until the condition holds. If it hasn't after `timeout`, a
    /// safety net for a stuck test, the wait records an issue at the caller.
    /// Every test queues for the main actor at once, which alone can take
    /// minutes on a slow Mac. So the timeout passes a second at a time, each
    /// back in that queue: what holds up the test holds up its timeout too.
    func met(within timeout: Duration = .seconds(120), sourceLocation: SourceLocation = #_sourceLocation) async {
        let isMet = self.isMet
        let waiting = Task { @MainActor in
            for await _ in Observations.untilFinished({ isMet() ? .finish : .next(()) }) {}
        }
        let watchdog = Task {
            var left = timeout
            while left > .zero {
                try await Task.sleep(for: min(left, .seconds(1)))
                left -= .seconds(1)
            }
            waiting.cancel()
        }
        // So a test's own time limit, which cancels it, ends the wait too.
        await withTaskCancellationHandler {
            await waiting.value
        } onCancel: {
            waiting.cancel()
        }
        watchdog.cancel()
        if !isMet() {
            Issue.record("The condition didn't hold within \(timeout).", sourceLocation: sourceLocation)
        }
    }
}
