import Foundation
import Observation
import PengkiKit

/// Runs no tool: each one a scan asks for runs until its task is cancelled,
/// as a slow brew or git would. Keeps what started and what was stopped.
@MainActor
@Observable
final class WaitingRunner: ProcessRunning {
    /// Every tool asked for, as its command line.
    private(set) var started: [String] = []
    /// The priority of the task that asked for each.
    private(set) var priorities: [TaskPriority] = []
    /// The ones that ended because their task was cancelled.
    private(set) var stopped: [String] = []

    nonisolated func locate(_ name: String) -> String? {
        name
    }

    /// A run that wouldn't stop when cancelled ends at once, unstopped.
    func run(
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
        self.started.append(command)
        self.priorities.append(Task.currentPriority)
        guard stopsWhenCancelled else {
            return nil
        }

        try? await Task.sleep(for: .seconds(3600))
        self.stopped.append(command)
        return nil
    }
}
