/// What a command line session does once its preflight passes: report, ask
/// and delete, with the engine it scans with, on the terminal it writes to,
/// in the report's words.
struct TerminalSweep {
    let engine: Engine
    let terminal: any Terminal
    let report: Report

    /// Scans, writing each line of the report as it comes, and returns the
    /// items that take up space.
    func scan() async -> [ItemResult] {
        self.terminal.write(self.report.scanning)

        var found: [ItemResult] = []
        // Written once the worktrees, which come after them, are in too.
        var extras: Extras?
        for await event in self.engine.scan() {
            switch event {
            case let .projectFolders(folders):
                self.terminal.write(self.report.projectFolders(folders))
            case let .warning(message):
                self.terminal.warn(message)
            case let .finished(result):
                if !result.isEmpty {
                    found.append(result)
                }
                self.terminal.write(self.report.row(result))
            case let .done(totalBytes, _):
                // Finder's figure, asked for here rather than by the scan,
                // which the app runs and has no use for it.
                await self.terminal.write(self.report.summary(
                    totalKilobytes: found.isEmpty ? nil : totalBytes / 1024,
                    freeBytes: self.engine.freeBytes(),
                ))
            case let .extras(listed):
                extras = listed
            case let .worktrees(worktrees):
                extras?.worktrees = worktrees
            case .started,
                 .progress,
                 .android,
                 .agents:
                break
            }
        }
        if let extras {
            self.terminal.write(self.report.extras(
                extras,
                staleDays: self.engine.config.staleDays,
                policy: self.engine.policy,
            ))
        }
        return found
    }

    /// Asks the question `--run` asks without `--yes`, and with it too for a
    /// development build in the account's own home, which it says first: nil
    /// on a yes, otherwise the status to exit with.
    func exitStatusIfDeclined(_ found: [ItemResult]) -> Int32? {
        guard self.terminal.inputIsInteractive else {
            self.terminal.warn(self.report.noOneToAsk(developmentNote: self.engine.developmentNote))
            return 1
        }

        if let note = self.engine.developmentNote {
            self.terminal.write("\(note)\n")
        }
        self.terminal.write(self.report.confirmation(totalKilobytes: found.reduce(0) { $0 + $1.kilobytes }))
        let answer = (self.terminal.readLine() ?? "").trimmingIFSWhitespace()
        guard ["y", "Y", "yes", "YES"].contains(answer) else {
            self.terminal.write("Nothing deleted.\n")
            return 0
        }

        return nil
    }

    /// Deletes each item found, then says how much space that freed.
    func delete(_ found: [ItemResult]) async {
        let before = await self.engine.freeBytes()
        for result in found {
            self.terminal.write(self.report.deleting(result))
            let outcome = await self.engine.clean(result, mode: .delete)
            outcome.warnings.forEach(self.terminal.warn)
        }
        await self.terminal.write(self.report.done(freeBefore: before, freeAfter: self.engine.freeBytes()))
    }
}
