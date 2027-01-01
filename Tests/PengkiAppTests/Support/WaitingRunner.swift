import Foundation
import Observation
import PengkiKit
import Synchronization

/// Runs no tool: each one a scan asks for runs until its task is cancelled,
/// as a slow brew or git would. Keeps what started and what was stopped.
///
/// Each is written down where it is asked for, and only waking the test waits
/// for the main actor. A scan gives Homebrew a minute, and on a busy Mac the
/// queue of tests there takes longer: a brew written down after it had been
/// stopped by then, and never counted as started.
@MainActor
@Observable
final class WaitingRunner: ProcessRunning {
    private struct Log {
        var started: [(command: String, priority: TaskPriority)] = []
        var stopped: [String] = []
    }

    @ObservationIgnored private nonisolated let log = Mutex(Log())
    /// Changes after the log does, for a test that waits on what it holds.
    private var changes = 0

    /// Every tool asked for, as its command line.
    var started: [String] {
        self.read { $0.started.map(\.command) }
    }

    /// The priority of the task that asked for each.
    var priorities: [TaskPriority] {
        self.read { $0.started.map(\.priority) }
    }

    /// The ones that ended because their task was cancelled.
    var stopped: [String] {
        self.read(\.stopped)
    }

    nonisolated func locate(_ name: String) -> String? {
        name
    }

    /// A run that wouldn't stop when cancelled ends at once, unstopped.
    nonisolated func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        // Once a scan is stopped, a real tool it goes on to ask for never starts.
        guard !stopsWhenCancelled || !Task.isCancelled else {
            return nil
        }

        let command = ([name] + arguments).joined(separator: " ")
        let priority = Task.currentPriority
        await self.write { $0.started.append((command, priority)) }
        guard stopsWhenCancelled else {
            return nil
        }

        try? await Task.sleep(for: .seconds(3600))
        await self.write { $0.stopped.append(command) }
        return nil
    }

    private func read<Value>(_ value: (Log) -> Value) -> Value {
        _ = self.changes
        return self.log.withLock { value($0) }
    }

    private nonisolated func write(_ change: @Sendable (inout Log) -> Void) async {
        self.log.withLock { change(&$0) }
        await MainActor.run {
            self.changes += 1
        }
    }
}
