import Foundation
import Synchronization

/// A read of a few files on a thread of its own, and the task waiting for it.
/// One that never returns can't be interrupted, so cancelling the task ends
/// the wait instead, as it does for a `DetachedWalk`: only the thread is lost.
/// The thread takes the task's priority.
final class DetachedRead<Value: Sendable>: Sendable {
    private struct State {
        /// Whether the read has ended, or no one waits for it any more.
        var isOver = false
        var waiting: CheckedContinuation<Value?, Never>?
    }

    private let read: @Sendable () -> Value
    private let state = Mutex(State())

    init(_ read: @escaping @Sendable () -> Value) {
        self.read = read
    }

    /// What the read returns, or nil once the task is cancelled. Asked once.
    func value() async -> Value? {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let isOver = self.state.withLock { state in
                    if !state.isOver {
                        state.waiting = continuation
                    }
                    return state.isOver
                }
                guard !isOver else {
                    continuation.resume(returning: nil)
                    return
                }

                let thread = Thread {
                    self.end(self.read())
                }
                thread.qualityOfService = WorkQuality().foundation
                thread.start()
            }
        } onCancel: {
            self.end(nil)
        }
    }

    private func end(_ value: Value?) {
        let waiting = self.state.withLock { state in
            state.isOver = true
            return state.waiting.take()
        }
        waiting?.resume(returning: value)
    }
}
