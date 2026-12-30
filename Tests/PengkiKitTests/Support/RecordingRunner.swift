import Foundation
import Synchronization
@testable import PengkiKit

/// Answers every run with the same output, and keeps what it was asked.
final class RecordingRunner: ProcessRunning {
    private struct Recorded {
        var calls: [[String]] = []
        var inputs: [Data] = []
        var stoppable: [[String]] = []
    }

    private let output: String
    private let status: Int32
    private let recorded = Mutex(Recorded())

    init(output: String, status: Int32 = 0) {
        self.output = output
        self.status = status
    }

    var calls: [[String]] {
        self.recorded.withLock { $0.calls }
    }

    var inputs: [Data] {
        self.recorded.withLock { $0.inputs }
    }

    /// The calls that asked to stop when their task is cancelled.
    var stoppableCalls: [[String]] {
        self.recorded.withLock { $0.stoppable }
    }

    func locate(_ name: String) -> String? {
        name
    }

    func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        self.recorded.withLock { recorded in
            recorded.calls.append([name] + arguments)
            if let input {
                recorded.inputs.append(input)
            }
            if stopsWhenCancelled {
                recorded.stoppable.append([name] + arguments)
            }
        }
        return ProcessOutput(status: self.status, standardOutput: Data(self.output.utf8))
    }
}
