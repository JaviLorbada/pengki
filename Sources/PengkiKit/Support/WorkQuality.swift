import Dispatch
import Foundation

/// The quality of service for what a task runs outside Swift concurrency: a
/// queue, a thread or a tool. None of them takes the task's priority by
/// itself, so each asks for it here as it starts.
///
/// Utility for a task no one waits for, as the daily scan's is, and
/// user-initiated for any other.
struct WorkQuality {
    let dispatch: DispatchQoS.QoSClass
    /// The same, as `Thread` and `Process` take it.
    let foundation: QualityOfService

    init(_ priority: TaskPriority = Task.currentPriority) {
        let isAwaited = priority > .utility
        self.dispatch = isAwaited ? .userInitiated : .utility
        self.foundation = isAwaited ? .userInitiated : .utility
    }
}
