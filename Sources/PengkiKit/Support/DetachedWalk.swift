import Foundation
import Synchronization

/// One folder's walk on a thread of its own, and the task waiting for it.
/// A read that never returns, as when macOS waits for someone to allow
/// access to a folder, can't be interrupted, so the task can stop waiting
/// instead. The thread holds nothing but this walk, and should the read
/// ever return, the walk stops at its next entry.
final class DetachedWalk: Sendable {
    private struct State {
        /// The folder the walk reads next: the last one it went into.
        var folder: String
        /// Whether the walk has ended, or no one waits for it any more.
        var isOver = false
        /// The folder the wait gave up on, once it has.
        var abandoned: String?
        var waiting: CheckedContinuation<String?, Never>?
    }

    private let root: String
    private let state: Mutex<State>

    init(_ root: String) {
        self.root = root
        self.state = Mutex(State(folder: root))
    }

    /// Starts the walk, `visit` deciding at each entry. It runs on a thread
    /// rather than one of the few Swift concurrency and GCD share, which a
    /// walk that never ends would keep from every later scan. The thread takes
    /// the calling task's priority.
    func start(with walker: any FolderWalking, visit: @escaping @Sendable (FileTree.Entry) -> FileTree.Decision) {
        let thread = Thread {
            walker.walk(self.root) { entry in
                guard !self.state.withLock({ $0.isOver }) else {
                    return .stop
                }

                let decision = visit(entry)
                if decision == .proceed, entry.kind == .directory {
                    self.state.withLock { $0.folder = entry.path }
                }
                return decision
            }
            self.end(abandoning: false)
        }
        thread.qualityOfService = WorkQuality().foundation
        thread.start()
    }

    /// Waits until the walk ends, or the task is cancelled, which ends the
    /// walk too: nil. Once `limit` passes it stops waiting, and returns the
    /// folder the walk was reading.
    func wait(within limit: Duration?) async -> String? {
        let timer = limit.map { limit in
            Task {
                try? await Task.sleep(for: limit)
                if !Task.isCancelled {
                    self.end(abandoning: true)
                }
            }
        }
        defer { timer?.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
                let abandoned: String?? = self.state.withLock { state in
                    if !state.isOver {
                        state.waiting = continuation
                    }
                    return state.isOver ? .some(state.abandoned) : nil
                }
                if let abandoned {
                    continuation.resume(returning: abandoned)
                }
            }
        } onCancel: {
            self.end(abandoning: false)
        }
    }

    /// Ends the wait, and the walk at its next entry. Abandoning it, the
    /// wait returns the folder the walk was reading.
    private func end(abandoning: Bool) {
        let (waiting, abandoned) = self.state.withLock { state in
            if abandoning, !state.isOver {
                state.abandoned = state.folder
            }
            state.isOver = true
            defer { state.waiting = nil }
            return (state.waiting, state.abandoned)
        }
        waiting?.resume(returning: abandoned)
    }
}
