import Darwin
import Foundation
import Synchronization

/// One run of a tool, which can be stopped. Foundation starts each tool as
/// the leader of a process group of its own, so stopping it reaches the
/// processes it started too, such as the ruby and git brew starts.
final class ChildProcess: Sendable {
    private struct State {
        var waiting: CheckedContinuation<ProcessOutput?, Never>?
        var processGroup: pid_t?
        var stopped = false
        /// Handed to the launch, which hasn't returned yet.
        var running = false
        /// Asked to end, and not yet gone or forced.
        var ending = false
    }

    private let executable: String
    private let arguments: [String]
    private let environment: [String: String]
    private let input: Data?
    private let passthrough: Bool
    /// How long the processes get to exit on SIGTERM, which lets git remove
    /// its lock files, before SIGKILL ends whatever is left.
    private let grace = DispatchTimeInterval.seconds(1)
    /// How often the group is checked for processes left, once asked to end.
    private let checkInterval = DispatchTimeInterval.milliseconds(10)
    private let stopping: StoppingTools
    private let started: @Sendable () -> Void
    private let state = Mutex(State())

    /// - Parameters:
    ///   - stopping: hears when the tool is asked to end, and when it and
    ///     everything it started have, or were forced to.
    ///   - started: runs once the tool has started, before its process
    ///     group is known, where the tests hold the launch.
    init(
        executable: String,
        arguments: [String],
        environment: [String: String],
        input: Data?,
        passthrough: Bool,
        stopping: StoppingTools,
        started: @escaping @Sendable () -> Void = {},
    ) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.input = input
        self.passthrough = passthrough
        self.stopping = stopping
        self.started = started
    }

    /// What the tool printed and how it exited, once it has exited and its
    /// output is read to the end. Nil when it can't start, or at once when
    /// it is stopped: a process it started may hold the output open. The tool
    /// runs at the calling task's priority, and so does what it starts.
    func run() async -> ProcessOutput? {
        let quality = WorkQuality()
        return await withCheckedContinuation { continuation in
            let stopped = self.state.withLock { state in
                if !state.stopped {
                    state.waiting = continuation
                    state.running = true
                }
                return state.stopped
            }
            guard !stopped else {
                continuation.resume(returning: nil)
                return
            }

            DispatchQueue.global(qos: quality.dispatch).async {
                let output = self.launch(at: quality)
                let waiting = self.state.withLock { state in
                    state.running = false
                    return state.waiting.take()
                }
                waiting?.resume(returning: output)
                // A tool that couldn't start has no group for `end` to follow.
                if output == nil {
                    self.ended()
                }
            }
        }
    }

    /// Ends the tool and every process in its group, and makes `run` return nil.
    /// A run under way counts as ending from here, even before its group is
    /// known, so a wait that starts now lasts until the tool has ended.
    func stop() {
        let (waiting, processGroup) = self.state.withLock { state in
            if state.running, !state.stopped {
                self.stopping.began()
                state.ending = true
            }
            state.stopped = true
            return (state.waiting.take(), state.processGroup)
        }
        waiting?.resume(returning: nil)
        if let processGroup {
            self.end(processGroup)
        }
    }

    private func launch(at quality: WorkQuality) -> ProcessOutput? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: self.executable)
        process.arguments = self.arguments
        process.environment = self.environment
        // A tool doesn't take the priority of the thread that starts it.
        process.qualityOfService = quality.foundation
        let inputPipe = self.input.map { _ in Pipe() }
        process.standardInput = inputPipe ?? FileHandle.nullDevice
        let pipe = Pipe()
        if !self.passthrough {
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
        }
        do {
            try process.run()
        } catch {
            return nil
        }
        self.started()
        let stopped = self.state.withLock { state in
            state.processGroup = process.processIdentifier
            return state.stopped
        }
        if stopped {
            self.end(process.processIdentifier)
        }
        if let inputPipe, let input {
            // Written from another thread, so a large input can't block on
            // a full pipe while its output goes unread. A tool that exits
            // without reading it, as a test's stub may, makes the write
            // fail rather than raise SIGPIPE.
            _ = fcntl(inputPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            DispatchQueue.global(qos: quality.dispatch).async {
                try? inputPipe.fileHandleForWriting.write(contentsOf: input)
                try? inputPipe.fileHandleForWriting.close()
            }
        }
        let data = self.passthrough ? Data() : pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return ProcessOutput(status: process.terminationStatus, standardOutput: data)
    }

    /// SIGTERM to the group, then SIGKILL once the grace has passed, if
    /// anything is left of it.
    private func end(_ processGroup: pid_t) {
        killpg(processGroup, SIGTERM)
        self.follow(processGroup, until: .now() + self.grace)
    }

    /// Checks the group until it is gone or its time is up. The tool exiting
    /// isn't enough: a process it started can ignore SIGTERM and run on, its
    /// output closed.
    private func follow(_ processGroup: pid_t, until deadline: DispatchTime) {
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + self.checkInterval) {
            // Only ESRCH says the group is gone. EPERM comes for one whose
            // processes have exited but aren't reaped yet.
            let remains = killpg(processGroup, 0) == 0 || errno != ESRCH
            if remains, .now() < deadline {
                self.follow(processGroup, until: deadline)
                return
            }
            if remains {
                killpg(processGroup, SIGKILL)
            }
            self.ended()
        }
    }

    /// The tool asked to end has, with everything in its group, or the
    /// SIGKILL went out, or it never started. Tells `stopping` once.
    private func ended() {
        let wasEnding = self.state.withLock { state in
            let ending = state.ending
            state.ending = false
            return ending
        }
        if wasEnding {
            self.stopping.finished()
        }
    }
}
