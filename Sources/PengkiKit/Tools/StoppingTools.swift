import Synchronization

/// The tools a runner has stopped that haven't ended yet. Each is asked to
/// end with SIGTERM, then forced with SIGKILL once its grace has passed,
/// and that SIGKILL comes from this process: an app quitting waits here
/// first, or what ignores SIGTERM runs on after it.
public final class StoppingTools: Sendable {
    private struct State {
        /// How many tools are ending.
        var ending = 0
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    public init() {}

    /// Returns once every tool being stopped has ended, at once when none
    /// is: a second at most, when the last is forced.
    public func ended() async {
        await withCheckedContinuation { continuation in
            let none = self.state.withLock { state in
                if state.ending > 0 {
                    state.waiting.append(continuation)
                }
                return state.ending == 0
            }
            if none {
                continuation.resume()
            }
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
                state.waiting = []
            }
            return state.waiting
        }
        for continuation in waiting {
            continuation.resume()
        }
    }
}
