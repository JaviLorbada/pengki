import Synchronization

/// The tools a runner has stopped that haven't ended yet. Each is asked to
/// end with SIGTERM, then forced with SIGKILL once its grace has passed,
/// and that SIGKILL comes from this process: an app quitting waits here
/// first, or what ignores SIGTERM runs on after it.
public final class StoppingTools: Sendable {
    private struct State {
        /// How many tools are ending.
        var ending = 0
        /// The waits not over yet, by the number each was given.
        var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
        var nextWait = 0
    }

    private let state = Mutex(State())

    public init() {}

    /// Returns once every tool being stopped has ended, at once when none
    /// is: a second at most, when the last is forced. Cancelling the task
    /// ends the wait at once too, so a caller can put a limit on it.
    public func ended() async {
        let wait = self.state.withLock { state in
            defer {
                state.nextWait += 1
            }
            return state.nextWait
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let over = self.state.withLock { state in
                    guard state.ending > 0, !Task.isCancelled else {
                        return true
                    }

                    state.waiting[wait] = continuation
                    return false
                }
                if over {
                    continuation.resume()
                }
            }
        } onCancel: {
            let continuation = self.state.withLock { $0.waiting.removeValue(forKey: wait) }
            continuation?.resume()
        }
    }

    /// A tool was asked to end.
    func began() {
        self.state.withLock { $0.ending += 1 }
    }

    /// A tool asked to end has, or was forced to.
    func finished() {
        let waiting = self.state.withLock { state in
            state.ending -= 1
            guard state.ending == 0 else {
                return [CheckedContinuation<Void, Never>]()
            }

            defer {
                state.waiting = [:]
            }
            return Array(state.waiting.values)
        }
        for continuation in waiting {
            continuation.resume()
        }
    }
}
