import Foundation
@testable import PengkiKit

/// Git before 2.36, whose `worktree list` doesn't know `-z`.
struct OldGit: ProcessRunning {
    let git: LiveProcessRunner

    func locate(_ name: String) -> String? {
        self.git.locate(name)
    }

    func run(
        _ name: String,
        _ arguments: [String],
        input: Data?,
        passthrough: Bool,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        guard !arguments.contains("worktree") || !arguments.contains("-z") else {
            return ProcessOutput(status: 129)
        }

        return await self.git.run(
            name, arguments, input: input, passthrough: passthrough, stopsWhenCancelled: stopsWhenCancelled,
        )
    }
}
