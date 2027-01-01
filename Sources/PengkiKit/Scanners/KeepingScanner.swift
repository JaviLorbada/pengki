/// A scanner of folders that can hold what nothing makes again, such as
/// commits. It keeps those, and looks once more right before a clean.
protocol KeepingScanner: Scanner {
    /// The warning that says `folder` isn't what the scan listed it as any
    /// more; nil when it still is, or when its item doesn't tell.
    func reasonItChanged(_ folder: String, policy: PathPolicy) -> String?
    /// The warning that says why `folder`, one of `result`'s, stays; nil when
    /// it can go.
    func reasonToKeep(
        _ folder: String,
        of result: ItemResult,
        config: ScanConfig,
        dependencies: Dependencies,
        policy: PathPolicy,
    ) async -> String?
}

extension KeepingScanner {
    func reasonItChanged(_: String, policy _: PathPolicy) -> String? {
        nil
    }
}
