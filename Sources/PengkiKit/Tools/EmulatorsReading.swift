/// Whether an Android emulator is running.
public protocol EmulatorsReading: Sendable {
    /// `name` is what the emulator starts by, `Pixel_8` for `Pixel_8.ini`.
    /// Nil when it can't be told.
    func isRunning(_ name: String) async -> Bool?
}
