import Darwin

/// Asks `pgrep` for this account's processes. `gradle --status` sees only
/// daemons of its own version, and needs a Gradle to run.
struct PgrepGradleUsers: GradleUsersReading {
    let runner: any ProcessRunning

    func isRunning(_ user: GradleUser) async -> Bool? {
        let arguments = ["-qf", "-U", String(getuid()), self.pattern(of: user)]
        // It exits with 0 for a match, 1 for none, and more when it failed.
        return switch await self.runner.run("pgrep", arguments, stopsWhenCancelled: true)?.status {
        case 0:
            true
        case 1:
            false
        default:
            nil
        }
    }

    private func pattern(of user: GradleUser) -> String {
        switch user {
        case .daemon:
            // Java's main class, then Gradle's version.
            #"org\.gradle\.launcher\.daemon\.bootstrap\.GradleDaemon [0-9]"#
        case .androidStudio:
            #"/Android Studio[^/]*\.app/Contents/MacOS/studio"#
        }
    }
}
