import Darwin

/// Asks `pgrep` for this account's emulators. The lock files in an emulator's
/// folder can't tell: they stay behind after a crash.
struct PgrepEmulators: EmulatorsReading {
    let runner: any ProcessRunning

    func isRunning(_ name: String) async -> Bool? {
        // The `emulator` command turns into `qemu-system-aarch64`, or its
        // `-headless` one, and keeps its arguments: `-avd Pixel_8` or `@Pixel_8`.
        let literal = name.map { $0.isASCII && $0.isPunctuation && $0 != "_" ? "\\\($0)" : "\($0)" }.joined()
        let pattern = "qemu-system-[^ ]+ (.* )?(-avd |@)\(literal)( |$)"
        let arguments = ["-qf", "-U", String(getuid()), pattern]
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
}
