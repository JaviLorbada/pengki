/// Finds the app a folder in Library belongs to. Live, macOS's own list of
/// apps says; tests set the answers.
protocol AppFinding: Sendable {
    /// Nil when no app installed keeps `path`.
    func app(keeping path: String) async -> KeepingApp?
}
